import XCTest
@testable import GoEngine

/// Tests du Bloc 4 : API publique (answer, levelSetup).
/// Transposition fidèle de core/test/engine.test.js.
final class Block4Tests: XCTestCase {

    override func setUp() {
        super.setUp()
        setClock { 0 }
    }

    override func tearDown() {
        setClock { Date().timeIntervalSince1970 * 1000.0 }
        super.tearDown()
    }

    // MARK: - Tests transcrits de engine.test.js

    /// Transcrit la partie levelSetup de : Deno.test("handicap et échelle de niveau")
    /// (la partie placeHandicap est dans Block1Tests.testPlaceHandicap)
    func testLevelSetup() {
        let path: [(kyu: Int, human: UInt8, stones: Int)] = [
            (12, blackStone, 4), (11, blackStone, 3), (10, blackStone, 2), (9, blackStone, 1), (8, blackStone, 0),
            (7, whiteStone, 0), (6, whiteStone, 1), (5, whiteStone, 2), (4, whiteStone, 3), (3, whiteStone, 4)
        ]
        XCTAssertEqual(maxLevel - minLevel + 1, path.count)
        for (i, e) in path.enumerated() {
            let s = levelSetup(i)
            XCTAssertEqual(s.level, i)
            XCTAssertEqual(s.kyu, e.kyu)
            XCTAssertEqual(s.human, e.human)
            XCTAssertEqual(s.stones, e.stones)
            XCTAssertEqual(s.komi, e.stones > 0 ? 0.5 : 6.5)
            XCTAssertEqual(replay([], e.stones).0.turn, e.stones >= 2 ? whiteStone : blackStone)
        }
        XCTAssertEqual(levelSetup(startLevel).kyu, 12)
        XCTAssertEqual(levelSetup(0).label, "12 kyu · vous jouez Noir · 4 pierres de handicap")
        XCTAssertEqual(levelSetup(5).label, "7 kyu · vous jouez Blanc")
        XCTAssertEqual(levelSetup(6).label, "6 kyu · vous jouez Blanc · 1 pierre de handicap")
        XCTAssertEqual(levelSetup(99).level, maxLevel)
        XCTAssertEqual(levelSetup(-1).level, minLevel)
        for f in forceChoices { XCTAssertTrue(engineStrengths.indices.contains(f.strength), f.label) }

        // Les forces sont strictement croissantes en playouts
        for i in 1..<engineStrengths.count {
            XCTAssertGreaterThan(engineStrengths[i].playouts, engineStrengths[i - 1].playouts)
        }
    }

    // MARK: - Tests de l'API answer()

    /// Vérifie que answer("analyse") retourne un ownership de la bonne taille.
    func testAnswerAnalyse() {
        let req = AnswerRequest(
            kind: "analyse",
            moves: [pt(4, 4), pt(2, 2)],
            komi: 6.5,
            seed: 3
        )
        let result = answer(req, quick: true)
        guard case .analyse(let ownership) = result else {
            XCTFail("answer(analyse) devrait retourner .analyse")
            return
        }
        XCTAssertEqual(ownership.count, cellCount)
    }

    /// Vérifie que answer("hint") retourne un coup légal sans abandon.
    func testAnswerHint() {
        let req = AnswerRequest(
            kind: "hint",
            moves: [pt(4, 4), pt(2, 2)],
            komi: 6.5,
            seed: 3
        )
        let result = answer(req, quick: true)
        guard case .move(let genmoveResult) = result else {
            XCTFail("answer(hint) devrait retourner .move")
            return
        }
        XCTAssertTrue(genmoveResult.resign != true, "le conseil n'abandonne jamais")
        XCTAssertEqual(genmoveResult.ownership.count, cellCount)
    }

    /// Vérifie que answer() (coup normal) retourne un coup légal.
    func testAnswerNormalMove() {
        let req = AnswerRequest(
            kind: "move",
            moves: [pt(4, 4), pt(2, 2)],
            komi: 6.5,
            level: 4,
            seed: 3
        )
        let result = answer(req, quick: true)
        guard case .move(let genmoveResult) = result else {
            XCTFail("answer(move) devrait retourner .move")
            return
        }
        // Le coup doit être légal ou passMove
        let (b, _) = replay(req.moves, 0)
        XCTAssertTrue(
            genmoveResult.move == passMove || wouldBeLegal(b, genmoveResult.move, b.turn),
            "le coup doit être légal"
        )
    }

    /// Vérifie que answer() gère le handicap.
    func testAnswerWithHandicap() {
        let req = AnswerRequest(
            kind: "move",
            moves: [],
            komi: 0.5,
            level: 0,
            stones: 5,
            seed: 1
        )
        let result = answer(req, quick: true)
        guard case .move(let genmoveResult) = result else {
            XCTFail("answer devrait retourner .move")
            return
        }
        // Avec 5 pierres de handicap, c'est aux blancs de jouer
        let (b, _) = replay([], 5)
        XCTAssertEqual(b.turn, whiteStone)
        XCTAssertTrue(
            genmoveResult.move == passMove || wouldBeLegal(b, genmoveResult.move, b.turn),
            "le coup doit être légal pour les blancs"
        )
    }
}
