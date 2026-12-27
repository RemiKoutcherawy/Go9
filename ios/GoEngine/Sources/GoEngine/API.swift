// API publique : answer(), levelSetup(), constantes de niveau.
// Point d'entrée unique pour l'UI / le worker, miroir de answer() en JS.
// Port fidèle de engine.js.

import Foundation

// MARK: - Forces

/// Force proposée au joueur, indépendante de son kyu ; strength est un indice dans engineStrengths.
public struct Force: Equatable, Sendable {
    public let label: String
    public let strength: Int
}

public let forceChoices = [
    Force(label: "Facile", strength: 1),
    Force(label: "Moyen", strength: 3),
    Force(label: "Fort", strength: 7)
]
public let defaultForce = 1

// MARK: - Constantes de niveau

/// Niveaux 0 à 9, de 12 à 3 kyu : le joueur a Noir jusqu'à 8 kyu, Blanc ensuite.
/// Noir reçoit de 4 à 0 pierres, puis de 0 à 4.
public let minLevel = 0
public let startLevel = 0
public let maxLevel = 9

// MARK: - LevelSetup

public struct LevelSetup: Equatable {
    public let level: Int
    public let kyu: Int
    public let human: UInt8
    public let stones: Int
    public let komi: Double
    public let label: String
}

/// Configure le niveau de jeu : kyu, couleur du joueur, handicap et komi.
/// Une pierre de handicap : Noir joue le premier coup, sans komi. Le komi de 6,5 ne vaut qu'à égalité.
public func levelSetup(_ level: Int) -> LevelSetup {
    let lv = max(minLevel, min(maxLevel, level))
    let kyu = 12 - lv
    let human = lv <= 4 ? blackStone : whiteStone
    let stones = lv <= 4 ? 4 - lv : lv - 5
    let handicap = stones > 0 ? " · \(stones) pierre\(stones > 1 ? "s" : "") de handicap" : ""
    return LevelSetup(
        level: lv, kyu: kyu, human: human, stones: stones, komi: stones > 0 ? 0.5 : 6.5,
        label: "\(kyu) kyu · vous jouez \(human == blackStone ? "Noir" : "Blanc")\(handicap)"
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
    public var cancel: CancelToken?

    public init(kind: String, moves: [Int], komi: Double? = nil,
                level: Int? = nil, stones: Int? = nil, seed: UInt32? = nil,
                cancel: CancelToken? = nil) {
        self.kind = kind
        self.moves = moves
        self.komi = komi
        self.level = level
        self.stones = stones
        self.seed = seed
        self.cancel = cancel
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
            history: history,
            cancel: req.cancel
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
        timeMs: quick ? 700 : moveTimeLimit,
        seed: req.seed,
        history: history
    ))
    return .move(result)
}
