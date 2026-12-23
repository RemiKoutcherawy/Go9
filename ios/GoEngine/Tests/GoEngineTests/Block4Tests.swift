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
        XCTAssertEqual(levelSetup(LEVEL_START).stones, 5)
        XCTAssertEqual(levelSetup(LEVEL_FLOOR).stones, 9)
        XCTAssertEqual(levelSetup(LEVEL_START - 1).stones, 6)
        XCTAssertEqual(levelSetup(0).label, "Niveau 1 · 9 pierres")

        let lv9 = levelSetup(9)
        XCTAssertEqual(lv9.level, 9)
        XCTAssertEqual(lv9.stones, 0)
        XCTAssertEqual(lv9.komi, 6.5)
        XCTAssertEqual(lv9.strength, 0)
        XCTAssertEqual(lv9.label, "Niveau 10")

        XCTAssertEqual(levelSetup(LEVEL_CEIL).strength, STRENGTHS.count - 1)
        XCTAssertEqual(levelSetup(99).level, LEVEL_CEIL, "les anciens niveaux sont ramenés au maximum")

        // Les forces sont strictement croissantes en playouts
        for i in 1..<STRENGTHS.count {
            XCTAssertGreaterThan(STRENGTHS[i].playouts, STRENGTHS[i - 1].playouts)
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
        XCTAssertEqual(ownership.count, SIZE)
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
        XCTAssertEqual(genmoveResult.ownership.count, SIZE)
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
        // Le coup doit être légal ou PASS
        let (b, _) = replay(req.moves, 0)
        XCTAssertTrue(
            genmoveResult.move == PASS || wouldBeLegal(b, genmoveResult.move, b.turn),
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
        XCTAssertEqual(b.turn, WHITE)
        XCTAssertTrue(
            genmoveResult.move == PASS || wouldBeLegal(b, genmoveResult.move, b.turn),
            "le coup doit être légal pour les blancs"
        )
    }
}
