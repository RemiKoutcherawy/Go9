import XCTest
@testable import GoEngine

/// Tests du Bloc 3 : MCTS (genmove, estimateOwnership, search).
/// Transposition fidèle de core/test/engine.test.js.
///
/// Une horloge factice (toujours 0) est injectée pour garantir le déterminisme :
/// la boucle de recherche ne s'arrête que sur le nombre de playouts,
/// jamais sur le temps écoulé — comme en JS quand les playouts sont assez rapides.
final class Block3Tests: XCTestCase {

    override func setUp() {
        super.setUp()
        setClock { 0 }
    }

    override func tearDown() {
        setClock { Date().timeIntervalSince1970 * 1000.0 }
        super.tearDown()
    }

    // MARK: - Helpers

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

    /// Transcrit : Deno.test("genmove joue un coup légal")
    func testGenmovePlaysLegalMove() {
        var b = Board()
        seq(&b, [(4, 4), (2, 2)])
        let r = genmove(b, GenmoveOptions(
            komi: 6.5, level: 4, seed: 3, history: Set([b.hash])
        ))
        XCTAssertTrue(r.move == passMove || wouldBeLegal(b, r.move, b.turn))
        XCTAssertEqual(r.ownership.count, cellCount)
        XCTAssertTrue(r.chance! >= 0 && r.chance! <= 1, "chances du coup joué")
        XCTAssertNotNil(r.reason)
    }

    /// Transcrit : Deno.test("au plancher, une capture évidente est jouée")
    func testObviousCaptureAtLowestLevel() {
        var b = Board()
        seq(&b, [(1, 0), (8, 8), (4, 4), (0, 0)])
        let r = genmove(b, GenmoveOptions(
            komi: 0.5, level: 0, playouts: 400, timeMs: 2000, seed: 11, history: Set([b.hash])
        ))
        XCTAssertEqual(r.move, pt(0, 1))
    }

    /// Transcrit : Deno.test("après une passe, l'ordinateur passe si rien d'utile ne reste")
    func testPassAfterPassWhenNothingUseful() {
        var b = Board()
        for y in 0..<9 {
            for x in 0..<4 { b.c[pt(x, y)] = blackStone }
        }
        for y in 0..<9 {
            for x in 5..<9 { b.c[pt(x, y)] = whiteStone }
        }
        b.turn = blackStone
        b.moves = 40
        XCTAssertTrue(play(&b, passMove))
        let r = genmove(b, GenmoveOptions(
            komi: 0.5, level: 4, playouts: 200, timeMs: 1500, seed: 9, history: Set([b.hash])
        ))
        XCTAssertEqual(r.move, passMove)
    }

    /// Transcrit : Deno.test("l'ordinateur abandonne s'il est trop en retard")
    func testResignWhenTooFarBehind() {
        // Pas d'abandon au début d'une partie à handicap
        var open = Board()
        placeHandicap(&open, 5)
        let early = genmove(open, GenmoveOptions(
            komi: 0.5, level: 0, playouts: 80, timeMs: 800, seed: 2, history: Set([open.hash])
        ))
        XCTAssertTrue(early.resign != true, "pas d'abandon au début d'une partie à handicap")

        // Abandon quand le score est perdu
        var b = Board()
        for y in 0..<9 { b.c[pt(4, y)] = blackStone }
        for y in 3..<6 {
            b.c[pt(7, y)] = whiteStone
            b.c[pt(8, y)] = whiteStone
        }
        b.turn = whiteStone
        b.moves = 30
        let r = genmove(b, GenmoveOptions(
            komi: 0.5, level: 0, playouts: 250, timeMs: 1500, seed: 5, history: Set([b.hash])
        ))
        XCTAssertTrue(r.resign == true, "abandon quand le score est perdu")

        // Le conseil n'abandonne jamais
        let hint = genmove(b, GenmoveOptions(
            komi: 0.5, level: 0, playouts: 250, timeMs: 1500, seed: 5, history: Set([b.hash]), resign: false
        ))
        XCTAssertTrue(hint.resign != true, "le conseil n'abandonne jamais")
    }

    /// Transcrit : Deno.test("après deux passes, les pierres mortes sont retirées du score")
    func testDeadStonesRemovedAfterTwoPasses() {
        for turn in [blackStone, whiteStone] {
            let b = place(
                column("E") + ["B8", "B6", "B4", "B2"],
                column("F") + ["C7", "C3"],
                turn
            )
            var b2 = b
            b2.moves = 40
            b2.passes = 2
            let ownership = estimateOwnership(b2, SearchOptions(
                komi: 6.5, playouts: 1500, timeMs: 20000, seed: 3
            ))
            let ownershipDouble = ownership.map { Double($0) }
            let dead = deadStones(b2, ownershipDouble)
            XCTAssertEqual(Array(dead).sorted(), [at("C7"), at("C3")].sorted())
            XCTAssertEqual(territoryScore(b2, dead, 6.5).margin, 0.5)
            XCTAssertEqual(b2.passes, 2, "la partie n'est pas modifiée")
        }
    }

    /// Transcrit : Deno.test("après une passe, la capture vise la bonne liberté")
    func testCaptureAfterPassTargetsRightLiberty() {
        var b = place(["B8", "A7", "B6", "D7", "E7"], ["B7", "H2"], whiteStone)
        XCTAssertTrue(play(&b, passMove))
        let r = genmove(b, GenmoveOptions(
            komi: 6.5, level: 5, playouts: 200, timeMs: 20000, seed: 3
        ))
        XCTAssertEqual(r.move, at("C7"))
    }

    /// Transcrit : Deno.test("une passe en début de partie ne fait pas passer l'ordinateur")
    func testEarlyPassDoesNotMakeComputerPass() {
        for stones in [0, 5] {
            for seed in [UInt32(1), UInt32(2), UInt32(3)] {
                var b = Board()
                placeHandicap(&b, stones)
                if stones > 0 { XCTAssertTrue(play(&b, at("C5"))) }
                XCTAssertTrue(play(&b, passMove))
                let r = genmove(b, GenmoveOptions(
                    komi: stones > 0 ? 0.5 : 6.5, level: 0, playouts: 400, timeMs: 20000, seed: seed
                ))
                XCTAssertNotEqual(r.move, passMove)
            }
        }
    }

    /// Transcrit : Deno.test("pas d'abandon si la recherche donne la partie gagnable")
    func testNoResignWhenSearchSaysWinnable() {
        let rows = [
            "OX.......", ".X.......", "XX.......", "OXXXXXX..", "OOOOOXX..",
            "...OXXXO.", "...OXXXO.", "...OOX.O.", ".....OO.."
        ]
        var b = Board()
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() {
                if ch != "." {
                    b.c[pt(x, y)] = ch == "X" ? blackStone : whiteStone
                }
            }
        }
        b.moves = 40
        let r = genmove(b, GenmoveOptions(
            komi: 6.5, level: 5, playouts: 1500, timeMs: 20000, seed: 3
        ))
        XCTAssertTrue(r.resign != true)
    }

    /// Transcrit : Deno.test("une pierre déjà morte n'est pas capturée à la place du gros coup")
    func testDeadStoneNotCapturedInsteadOfBigMove() {
        var b = place(
            ["B9", "B8", "A8", "C8", "D8", "D7", "D6", "C5", "D4", "B4"],
            ["C9", "F8", "F7", "F6", "F4", "G5", "F3", "D2"],
            blackStone
        )
        b.c[at("D9")] = 0
        b.moves = 24
        let r = genmove(b, GenmoveOptions(
            komi: 6.5, level: 7, playouts: 3000, timeMs: 20000, seed: 3
        ))
        XCTAssertNotEqual(r.move, at("D9"))
    }

    /// Transcrit : Deno.test("après une passe, une pierre déjà morte n'est pas capturée")
    func testDeadStoneNotCapturedAfterPass() {
        var b = place(
            column("E") + ["B9", "A8", "B7", "C7", "D8"],
            column("F") + ["B8"],
            whiteStone
        )
        b.moves = 40
        XCTAssertTrue(play(&b, passMove))
        let r = genmove(b, GenmoveOptions(
            komi: 6.5, level: 5, playouts: 2000, timeMs: 20000, seed: 3
        ))
        XCTAssertEqual(r.move, passMove)
    }
}
