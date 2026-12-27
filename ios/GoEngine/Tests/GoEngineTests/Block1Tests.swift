import XCTest
@testable import GoEngine

/// Tests du Bloc 1 : plateaux et règles (play, countLibs, captures, ko, suicide).
/// Transposition fidèle de core/test/engine.test.js.
final class Block1Tests: XCTestCase {

    // MARK: - Helpers (miroir des helpers JS)

    /// Équivalent de `seq` en JS : joue une série de coups, assert à chaque coup légal.
    private func seq(_ b: inout Board, _ ms: [(Int, Int)], file: StaticString = #filePath, line: UInt = #line) {
        for m in ms {
            XCTAssertTrue(play(&b, pt(m.0, m.1)), "coup illégal \(m)", file: file, line: line)
        }
    }

    /// Équivalent de `mk` en JS : construit un plateau avec pierres noires/blanches posées.
    private func mk(_ bl: [(Int, Int)], _ wh: [(Int, Int)], _ turn: UInt8) -> Board {
        var b = Board()
        for (x, y) in bl { b.c[pt(x, y)] = blackStone }
        for (x, y) in wh { b.c[pt(x, y)] = whiteStone }
        b.turn = turn
        b.moves = 10
        return b
    }

    // MARK: - Tests transcrits de engine.test.js

    /// Transcrit : Deno.test("capture et suicide")
    func testCaptureAndSuicide() {
        var b = Board()
        seq(&b, [(1, 0), (0, 0), (0, 1)])
        XCTAssertEqual(b.c[pt(0, 0)], 0)
        XCTAssertEqual(b.caps[Int(blackStone)], 1)
        XCTAssertFalse(play(&b, pt(0, 0)), "suicide refusé")
    }

    /// Transcrit : Deno.test("ko")
    func testKo() {
        var b = Board()
        seq(&b, [(1, 0), (2, 0), (0, 1), (3, 1), (1, 2), (2, 2), (5, 5), (1, 1), (2, 1)])
        XCTAssertEqual(b.c[pt(1, 1)], 0)
        XCTAssertFalse(play(&b, pt(1, 1)), "reprise immédiate refusée")
        seq(&b, [(7, 7), (6, 6)])
        XCTAssertTrue(play(&b, pt(1, 1)), "reprise après une menace")
    }

    /// Transcrit la partie placeHandicap de : Deno.test("handicap et échelle de niveau")
    /// (la partie levelSetup est dans Block4Tests)
    func testPlaceHandicap() {
        var b = Board()
        placeHandicap(&b, 5)
        XCTAssertEqual(b.turn, whiteStone)
        XCTAssertEqual(b.c[pt(4, 4)], blackStone)
        XCTAssertEqual(b.moves, 0, "les pierres de handicap ne sont pas des coups")
    }

    // MARK: - Tests de parité internes (zobristTable, RNG, pt/px/py)

    /// Vérifie que la table Zobrist Swift est identique à celle générée par le JS.
    /// Les valeurs de référence sont générées par core/test/zob_dump.js (Deno).
    func testZobristParity() throws {
        // Premières et dernières entrées de la table JS (générées par Deno)
        // Pour générer : deno run core/test/zob_dump.js
        let url = Bundle.module.url(forResource: "zob_reference", withExtension: "json", subdirectory: "Resources")!
        let data = try Data(contentsOf: url)
        let reference = try JSONDecoder().decode([Int32].self, from: data)
        XCTAssertEqual(zobristTable.count, reference.count, "taille de la table ZOB")
        for i in 0..<zobristTable.count {
            XCTAssertEqual(zobristTable[i], reference[i], "ZOB[\(i)] diffère")
        }
    }

    /// Vérifie que le RNG xorshift32 Swift produit la même séquence que le JS.
    func testRngParity() throws {
        let url = Bundle.module.url(forResource: "rng_reference", withExtension: "json", subdirectory: "Resources")!
        let data = try Data(contentsOf: url)
        // Format : { "seeds": [...], "sequences": [[...], ...] }
        struct RNGRef: Decodable {
            let seeds: [UInt32]
            let sequences: [[Double]]
        }
        let ref = try JSONDecoder().decode(RNGRef.self, from: data)
        for (idx, seed) in ref.seeds.enumerated() {
            let rng = makeRng(seed)
            let expected = ref.sequences[idx]
            for (i, exp) in expected.enumerated() {
                let got = rng()
                XCTAssertEqual(got, exp, accuracy: 1e-15, "RNG seed=\(seed) appel #\(i) diffère")
            }
        }
    }

    /// Vérifie pt/px/py contre les valeurs JS.
    func testPointConversion() {
        // pt(x, y) = (y+1)*rowStride + x + 1, px(p) = p%rowStride - 1, py(p) = floor(p/rowStride) - 1
        XCTAssertEqual(pt(0, 0), 12)
        XCTAssertEqual(pt(4, 4), 60)
        XCTAssertEqual(pt(8, 8), 108)
        XCTAssertEqual(px(pt(0, 0)), 0)
        XCTAssertEqual(py(pt(0, 0)), 0)
        XCTAssertEqual(px(pt(4, 4)), 4)
        XCTAssertEqual(py(pt(4, 4)), 4)
        XCTAssertEqual(px(pt(8, 8)), 8)
        XCTAssertEqual(py(pt(8, 8)), 8)
        // aller-retour pour tous les points
        for p in boardPoints {
            XCTAssertEqual(pt(px(p), py(p)), p, "aller-retour pt/px/py pour \(p)")
        }
    }

    /// Vérifie que wouldBeLegal et isEyeish se comportent comme attendu sur des cas simples.
    func testWouldBeLegalAndIsEyeish() {
        var b = Board()
        // Point vide au centre : légal
        XCTAssertTrue(wouldBeLegal(b, pt(4, 4), blackStone))
        // Après y avoir joué, plus légal
        XCTAssertTrue(play(&b, pt(4, 4)))
        XCTAssertFalse(wouldBeLegal(b, pt(4, 4), whiteStone))

        // isEyeish : un point entouré de pierres amies est un œil
        var b2 = Board()
        for (x, y) in [(3, 4), (5, 4), (4, 3), (4, 5)] {
            b2.c[pt(x, y)] = blackStone
        }
        XCTAssertTrue(isEyeish(b2, pt(4, 4), blackStone))
        XCTAssertFalse(isEyeish(b2, pt(4, 4), whiteStone))
    }
}
