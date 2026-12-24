import Foundation
@preconcurrency import GoEngine

// MARK: - GameState

/// État complet d'une partie, miroir de l'objet S dans web/app.js.
/// Codable pour la sauvegarde JSON (même format que localStorage "go9.v2").
struct GameState: Codable {
    var moves: [Int] = []
    var human: UInt8 = 1
    var komi: Double = 6.5
    var stones: Int = 0
    var strength: Int = 0
    var over: Bool = false
    var result: String = ""
    var hint: Int = 0
    var resume: Int = 0
    var levelAtStart: Int?
    var resultLine: String?

    // Non persistés (recalculés) :
    var scoring: ScoringInfo?
    var marks: ScoringInfo?

    enum CodingKeys: String, CodingKey {
        case moves, human, komi, stones, strength, over, result, hint, resume
        case levelAtStart, resultLine
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        moves = try c.decodeIfPresent([Int].self, forKey: .moves) ?? []
        human = try c.decodeIfPresent(UInt8.self, forKey: .human) ?? 1
        komi = try c.decodeIfPresent(Double.self, forKey: .komi) ?? 6.5
        stones = try c.decodeIfPresent(Int.self, forKey: .stones) ?? 0
        strength = try c.decodeIfPresent(Int.self, forKey: .strength) ?? 0
        over = try c.decodeIfPresent(Bool.self, forKey: .over) ?? false
        result = try c.decodeIfPresent(String.self, forKey: .result) ?? ""
        hint = try c.decodeIfPresent(Int.self, forKey: .hint) ?? 0
        resume = try c.decodeIfPresent(Int.self, forKey: .resume) ?? 0
        levelAtStart = try c.decodeIfPresent(Int.self, forKey: .levelAtStart)
        resultLine = try c.decodeIfPresent(String.self, forKey: .resultLine)
        scoring = nil
        marks = nil
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(moves, forKey: .moves)
        try c.encode(human, forKey: .human)
        try c.encode(komi, forKey: .komi)
        try c.encode(stones, forKey: .stones)
        try c.encode(strength, forKey: .strength)
        try c.encode(over, forKey: .over)
        try c.encode(result, forKey: .result)
        try c.encode(hint, forKey: .hint)
        try c.encode(resume, forKey: .resume)
        try c.encodeIfPresent(levelAtStart, forKey: .levelAtStart)
        try c.encodeIfPresent(resultLine, forKey: .resultLine)
    }

    /// Construit le plateau par replay des coups (miroir de build() dans app.js).
    func build() -> Board {
        let (b, _) = replay(moves, stones)
        return b
    }

    /// Quel camp joue le coup d'index i (miroir de mover() dans app.js).
    func mover(_ i: Int) -> UInt8 {
        let first: UInt8 = stones >= 2 ? 2 : 1
        return i % 2 == 0 ? first : UInt8(3) - first
    }
}

// MARK: - ScoringInfo

/// Résultat d'une analyse de score (pierres mortes + score japonais).
/// Non persisté : recalculé au chargement si nécessaire.
struct ScoringInfo {
    let dead: Set<Int>
    let score: TerritoryResult
}

// MARK: - GamePrefs

/// Préférences persistées, miroir de prefs dans web/app.js.
struct GamePrefs: Codable {
    var level: Int = LEVEL_START
    var force: Int = 0
    var language: Language = .french
    var showScore: Bool = false
    var showDead: Bool = false
    var stats: [GameStat] = []
    var game: GameState?

    enum CodingKeys: String, CodingKey {
        case level, force, language, showScore, showDead, stats, game
    }
}

// MARK: - GameStat

/// Une entrée de statistique de partie terminée.
/// Miroir du format web v3 : { won, tie, kyu, strength }.
struct GameStat: Codable {
    let won: Bool
    let tie: Bool
    let kyu: Int
    let strength: Int

    enum CodingKeys: String, CodingKey {
        case won, tie, kyu, strength
    }

    init(won: Bool, tie: Bool, kyu: Int, strength: Int) {
        self.won = won
        self.tie = tie
        self.kyu = kyu
        self.strength = strength
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        won = try c.decodeIfPresent(Bool.self, forKey: .won) ?? false
        tie = try c.decodeIfPresent(Bool.self, forKey: .tie) ?? false
        // Migration v2 : les anciennes stats avaient "level" au lieu de "kyu"/"strength".
        if let kyu = try? c.decodeIfPresent(Int.self, forKey: .kyu) {
            self.kyu = kyu
        } else {
            self.kyu = 0
        }
        self.strength = (try? c.decodeIfPresent(Int.self, forKey: .strength)) ?? 0
    }
}

// MARK: - PersistedBlob

/// Structure racine sauvegardée dans UserDefaults (même format JSON que le web v3).
struct PersistedBlob: Codable {
    var level: Int
    var force: Int
    var language: Language?
    var game: GameState?
    var showScore: Bool
    var showDead: Bool
    var stats: [GameStat]
}
