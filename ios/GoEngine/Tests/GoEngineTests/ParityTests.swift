import XCTest
@testable import GoEngine

/// Test de parité JS <-> Swift : rejoue 20 parties complètes générées par
/// core/test/parity_games.js (Deno) et vérifie que chaque coup produit par
/// le moteur Swift est identique à celui du moteur JS.
///
/// Le fichier JSON contient pour chaque partie : seed, level, stones, komi,
/// la liste des coups joués, et l'index du tour où l'abandon a eu lieu (-1 si non).
final class ParityTests: XCTestCase {

    override func setUp() {
        super.setUp()
        // Horloge factice identique à celle utilisée par parity_games.js
        setClock { 0 }
    }

    override func tearDown() {
        setClock { Date().timeIntervalSince1970 * 1000.0 }
        super.tearDown()
    }

    // MARK: - Structures de décodage JSON

    private struct ParityGame: Decodable {
        let seed: UInt32
        let level: Int
        let stones: Int
        let komi: Double
        let moves: [Int]
        let resignAt: Int
    }

    private struct ParityData: Decodable {
        let games: [ParityGame]
    }

    // MARK: - Test de parité

    func testParityWithJS() throws {
        let url = Bundle.module.url(
            forResource: "parity_games", withExtension: "json", subdirectory: "Resources"
        )!
        let data = try Data(contentsOf: url)
        let parity = try JSONDecoder().decode(ParityData.self, from: data)

        XCTAssertEqual(parity.games.count, 20, "20 parties attendues")

        var totalTurns = 0
        var totalMismatches = 0

        for (gameIdx, game) in parity.games.enumerated() {
            var movesSoFar: [Int] = []

            for turn in 0..<game.moves.count {
                let req = AnswerRequest(
                    kind: "move",
                    moves: movesSoFar,
                    komi: game.komi,
                    level: game.level,
                    stones: game.stones,
                    seed: game.seed
                )
                let result = answer(req, quick: false)

                guard case .move(let genmoveResult) = result else {
                    XCTFail("partie \(gameIdx) tour \(turn) : answer() devrait retourner .move")
                    return
                }

                let expected = game.moves[turn]
                let got = genmoveResult.move
                totalTurns += 1

                if got != expected {
                    totalMismatches += 1
                    XCTFail(
                        "partie \(gameIdx) (seed=\(game.seed), stones=\(game.stones)) " +
                        "tour \(turn) : coup Swift=\(got) (\(coord(got))) != coup JS=\(expected) (\(coord(expected))) " +
                        "[moves=\(movesSoFar)]"
                    )
                }

                // Vérifier aussi le drapeau resign au tour concerné
                if turn == game.resignAt {
                    XCTAssertEqual(
                        genmoveResult.resign, true,
                        "partie \(gameIdx) tour \(turn) : abandon attendu"
                    )
                }

                movesSoFar.append(expected)
            }

            // Vérifier l'abandon si la partie s'est terminée par resign
            if game.resignAt >= 0 && game.resignAt < game.moves.count + 1 {
                let req = AnswerRequest(
                    kind: "move",
                    moves: game.moves,
                    komi: game.komi,
                    level: game.level,
                    stones: game.stones,
                    seed: game.seed
                )
                let result = answer(req, quick: false)
                if case .move(let genmoveResult) = result {
                    XCTAssertEqual(
                        genmoveResult.resign, true,
                        "partie \(gameIdx) : abandon attendu au tour \(game.resignAt)"
                    )
                }
            }
        }

        XCTAssertEqual(totalMismatches, 0, "\(totalMismatches) divergences sur \(totalTurns) coups")
        print("Parité vérifiée : \(totalTurns) coups sur \(parity.games.count) parties, 0 divergence")
    }

    // MARK: - Helper pour afficher les coordonnées dans les messages d'erreur

    private func coord(_ p: Int) -> String {
        if p == passMove { return "PASS" }
        let cols = "ABCDEFGHJ"
        let x = px(p)
        let y = py(p)
        guard x >= 0 && x < 9 && y >= 0 && y < 9 else { return "?\(p)" }
        let col = cols[cols.index(cols.startIndex, offsetBy: x)]
        return "\(col)\(9 - y)"
    }
}
