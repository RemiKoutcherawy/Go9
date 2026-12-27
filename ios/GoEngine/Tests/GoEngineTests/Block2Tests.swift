import XCTest
@testable import GoEngine

/// Tests du Bloc 2 : mort-vivant et score (bensonAlive, deadStones, territoryScore,
/// tactical, analyze, suggest).
/// Transposition fidèle de core/test/engine.test.js.
final class Block2Tests: XCTestCase {

    // MARK: - Helpers (miroir des helpers JS)

    private func seq(_ b: inout Board, _ ms: [(Int, Int)], file: StaticString = #filePath, line: UInt = #line) {
        for m in ms {
            XCTAssertTrue(play(&b, pt(m.0, m.1)), "coup illégal \(m)", file: file, line: line)
        }
    }

    private func mk(_ bl: [(Int, Int)], _ wh: [(Int, Int)], _ turn: UInt8) -> Board {
        var b = Board()
        for (x, y) in bl { b.c[pt(x, y)] = blackStone }
        for (x, y) in wh { b.c[pt(x, y)] = whiteStone }
        b.turn = turn
        b.moves = 10
        return b
    }

    /// Convertit une coordonnée type "C7" en index de point.
    /// Colonnes : "ABCDEFGHJ" (sans I), lignes : 1-9 (1 en bas).
    private func at(_ s: String) -> Int {
        let cols = Array("ABCDEFGHJ")
        let x = cols.firstIndex(of: Character(String(s.prefix(1))))!
        let y = 9 - Int(s.dropFirst())!
        return pt(x, y)
    }

    private func place(_ bl: [String], _ wh: [String], _ turn: UInt8) -> Board {
        let xy: (String) -> (Int, Int) = { s in
            let p = self.at(s)
            return (px(p), py(p))
        }
        return mk(bl.map(xy), wh.map(xy), turn)
    }

    private func column(_ c: String) -> [String] {
        return (1...9).map { c + String($0) }
    }

    // MARK: - Tests transcrits de engine.test.js

    /// Transcrit : Deno.test("score japonais")
    func testJapaneseScore() {
        // Plateau vide : margin = -komi
        XCTAssertEqual(territoryScore(Board(), Set(), 6.5).margin, -6.5)

        // Mur noir en colonne 4, mur blanc en colonne 5
        var b = Board()
        for y in 0..<9 {
            b.c[pt(4, y)] = blackStone
            b.c[pt(5, y)] = whiteStone
        }
        let t = territoryScore(b, Set(), 0)
        XCTAssertEqual(t.black, 36)
        XCTAssertEqual(t.white, 27)
    }

    /// Transcrit : Deno.test("territoires d'une région encore ouverte")
    func testOpenRegionTerritory() {
        let b = mk([(2, 4)], [(6, 4)], blackStone)
        var own = [Double](repeating: 0, count: cellCount)
        for p in boardPoints {
            let side = px(p) < 4 ? 0.8 : -0.8
            own[p] = px(p) == 4 ? 0.1 : side
        }
        let open = territoryScore(b, Set(), 6.5, own)
        XCTAssertEqual([open.territory[1]!.count, open.territory[2]!.count], [35, 35])

        let strict = territoryScore(b, Set(), 6.5)
        XCTAssertEqual([strict.territory[1]!.count, strict.territory[2]!.count], [0, 0])
    }

    /// Transcrit : Deno.test("seki")
    func testSeki() {
        let b = mk(
            [(1, 0), (1, 1), (1, 2), (1, 3), (0, 3)],
            [(0, 1), (2, 0), (2, 1), (2, 2), (2, 3), (2, 4), (1, 4), (0, 4)],
            blackStone
        )
        let t = territoryScore(b, Set(), 6.5)
        XCTAssertEqual(t.seki.count, 6)
        XCTAssertFalse(t.territory[1]!.contains(pt(0, 0)), "point de seki neutre")
        XCTAssertFalse(t.territory[2]!.contains(pt(0, 0)), "point de seki neutre")
        XCTAssertEqual(t.territory[2]!.count, 81 - 13 - 2)
    }

    /// Transcrit : Deno.test("vie inconditionnelle de Benson")
    func testBensonAlive() {
        // Un simple mur n'a pas de vie inconditionnelle
        var wall = Board()
        for y in 0..<9 { wall.c[pt(4, y)] = blackStone }
        XCTAssertEqual(bensonAlive(wall, blackStone).count, 0)

        // Un groupe avec deux vrais yeux est vivant
        let eyes = mk(
            [(1, 0), (1, 1), (0, 2), (1, 2), (2, 2), (3, 2), (3, 1), (3, 0)],
            [],
            whiteStone
        )
        XCTAssertEqual(bensonAlive(eyes, blackStone).count, 8)
    }

    /// Transcrit : Deno.test("échelles")
    func testLadders() {
        let t = tactical(mk([(3, 4), (4, 3), (5, 5)], [(4, 4)], blackStone), pt(4, 4))
        XCTAssertEqual(t.status, "unsettled")
        XCTAssertEqual(t.attack, pt(5, 4))

        let safe = tactical(mk([(3, 4), (4, 3), (5, 5)], [(4, 4), (7, 1), (1, 7)], blackStone), pt(4, 4))
        XCTAssertEqual(safe.status, "safe")
    }

    /// Transcrit : Deno.test("armées et yeux")
    func testArmiesAndEyes() {
        let ring = analyze(mk(
            [(1, 0), (1, 1), (0, 2), (1, 2), (2, 2), (3, 2), (3, 1), (3, 0)],
            [],
            whiteStone
        ))
        XCTAssertEqual(ring.armies.count, 1)
        XCTAssertEqual(ring.armies[0].code, 6)
        XCTAssertEqual(ring.armies[0].eyes, 2)

        let links = analyze(mk([(2, 2), (3, 3), (5, 2)], [], whiteStone))
        XCTAssertEqual(links.aid[pt(2, 2)], links.aid[pt(3, 3)])
        XCTAssertNotEqual(links.aid[pt(2, 2)], links.aid[pt(5, 2)])
    }

    /// Transcrit : Deno.test("coups motivés")
    func testSuggestedMoves() {
        // Capture évidente
        let s1 = suggest(mk([(1, 0), (6, 6)], [(0, 0), (4, 4)], blackStone))
        XCTAssertEqual(s1.map[pt(0, 1)]?.reason, "capture")

        // Échelle (atari sur une pierre avec une seule liberté de fuite)
        let s2 = suggest(mk([(3, 4), (4, 3), (5, 5)], [(4, 4)], blackStone))
        XCTAssertEqual(s2.map[pt(5, 4)]?.reason, "ladder")

        // Sauvegarde (même position, mais c'est à blanc de jouer)
        let s3 = suggest(mk([(3, 4), (4, 3), (5, 5)], [(4, 4)], whiteStone))
        XCTAssertEqual(s3.map[pt(5, 4)]?.reason, "save")
    }
}
