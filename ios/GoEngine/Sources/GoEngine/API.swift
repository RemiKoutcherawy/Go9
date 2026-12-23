// API publique : answer(), levelSetup(), constantes de niveau.
// Point d'entrée unique pour l'UI / le worker, miroir de answer() en JS.
// Port fidèle de engine.js.

import Foundation

// MARK: - Constantes de niveau

/// Niveaux 0 à 7 : handicap de 9 à 2 pierres ; 8 : sans komi ; ensuite une force de plus par niveau.
public let LEVEL_FLOOR = 0
public let LEVEL_START = 4
public let LEVEL_CEIL = 8 + STRENGTHS.count

// MARK: - LevelSetup

public struct LevelSetup: Equatable {
    public let level: Int
    public let stones: Int
    public let komi: Double
    public let strength: Int
    public let label: String
}

/// Configure le niveau de jeu : handicap, komi et force de recherche.
public func levelSetup(_ level: Int) -> LevelSetup {
    let lv = max(LEVEL_FLOOR, min(LEVEL_CEIL, level))
    let label = "Niveau \(lv + 1)"
    if lv <= 7 {
        return LevelSetup(
            level: lv, stones: 9 - lv, komi: 0.5, strength: 0,
            label: "\(label) · \(9 - lv) pierres"
        )
    }
    if lv == 8 {
        return LevelSetup(
            level: lv, stones: 0, komi: 0.5, strength: 0,
            label: "\(label) · sans komi"
        )
    }
    return LevelSetup(
        level: lv, stones: 0, komi: 6.5, strength: lv - 9,
        label: label
    )
}

// MARK: - AnswerRequest / AnswerResult

/// Requête à answer() : kind ("analyse", "hint" ou coup normal),
/// historique des coups, komi, niveau, handicap, graine RNG.
public struct AnswerRequest {
    public var kind: String
    public var moves: [Int]
    public var komi: Double?
    public var level: Int?
    public var stones: Int?
    public var seed: UInt32?

    public init(kind: String, moves: [Int], komi: Double? = nil,
                level: Int? = nil, stones: Int? = nil, seed: UInt32? = nil) {
        self.kind = kind
        self.moves = moves
        self.komi = komi
        self.level = level
        self.stones = stones
        self.seed = seed
    }
}

/// Résultat de answer() : soit une analyse (ownership), soit un coup (genmove).
public enum AnswerResult {
    case analyse(ownership: [Float])
    case move(GenmoveResult)
}

// MARK: - answer

/// Point d'entrée principal du moteur.
/// - kind == "analyse" : retourne l'ownership estimé (pour l'affichage du score)
/// - kind == "hint" : retourne un coup conseillé (sans abandon)
/// - autre : retourne le coup joué par l'ordinateur au niveau demandé
///
/// `quick` réduit les budgets quand le moteur tourne sur le fil principal.
public func answer(_ req: AnswerRequest, quick: Bool = false) -> AnswerResult {
    let (b, history) = replay(req.moves, req.stones ?? 0)
    var board = b
    // Après un score contesté, la partie reprend malgré les passes accumulées :
    // seule la dernière compte.
    if board.passes >= 2 { board.passes = 1 }

    if req.kind == "analyse" {
        let ownership = estimateOwnership(board, SearchOptions(
            komi: req.komi ?? 0,
            playouts: quick ? 1500 : 4000,
            timeMs: quick ? 2000 : 4000,
            seed: req.seed ?? 12345,
            history: history
        ))
        return .analyse(ownership: ownership)
    }

    if req.kind == "hint" {
        let result = genmove(board, GenmoveOptions(
            komi: req.komi,
            playouts: quick ? 4000 : 20000,
            timeMs: quick ? 2500 : 4000,
            seed: req.seed,
            history: history,
            resign: false
        ))
        return .move(result)
    }

    let result = genmove(board, GenmoveOptions(
        komi: req.komi,
        level: req.level,
        timeMs: quick ? 700 : MOVE_TIME,
        seed: req.seed,
        history: history
    ))
    return .move(result)
}
