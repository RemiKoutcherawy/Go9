import Foundation
@preconcurrency import GoEngine

// MARK: - Persistence

/// Sauvegarde/chargement local, équivalent de localStorage dans web/app.js.
/// Clé "go9.v3" (migration depuis "go9.v2" : seuls les réglages et le bilan
/// sont repris, le parcours commence à 12 kyu — miroir de loadPrefs() web).
enum Persistence {
    static let key = "go9.v3"
    static let oldKey = "go9.v2"

    static func save(_ blob: PersistedBlob) {
        do {
            let data = try JSONEncoder().encode(blob)
            UserDefaults.standard.set(data, forKey: key)
        } catch {
            // Stockage indisponible : la partie continue sans sauvegarde.
        }
    }

    static func load() -> PersistedBlob? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(PersistedBlob.self, from: data)
    }

    /// Charge les préférences avec les mêmes valeurs par défaut que start() dans app.js.
    /// Migration v2 -> v3 : seuls showScore, showDead et stats sont repris.
    static func loadPrefs() -> GamePrefs {
        if let blob = load() {
            let level = max(LEVEL_FLOOR, min(LEVEL_CEIL, blob.level))
            let force = FORCES.indices.contains(blob.force) ? blob.force : 0
            return GamePrefs(
                level: level,
                force: force,
                language: blob.language ?? .french,
                showScore: blob.showScore,
                showDead: blob.showDead,
                stats: blob.stats,
                game: blob.game
            )
        }
        // Migration depuis l'ancienne clé v2
        if let oldData = UserDefaults.standard.data(forKey: oldKey),
           let old = try? JSONDecoder().decode(LegacyBlob.self, from: oldData) {
            return GamePrefs(
                level: LEVEL_START,
                force: 0,
                language: .french,
                showScore: old.showScore,
                showDead: old.showDead,
                stats: old.stats,
                game: nil
            )
        }
        return GamePrefs(
            level: LEVEL_START,
            force: 0,
            language: .french,
            showScore: false,
            showDead: false,
            stats: [],
            game: nil
        )
    }

    /// Sauvegarde l'état courant (prefs + game), miroir de save() dans app.js.
    /// Les marks et scoring ne sont pas persistés (recalculés au chargement).
    static func saveState(prefs: GamePrefs, game: GameState) {
        var gameToSave = game
        gameToSave.scoring = nil
        gameToSave.marks = nil
        let blob = PersistedBlob(
            level: prefs.level,
            force: prefs.force,
            language: prefs.language,
            game: gameToSave,
            showScore: prefs.showScore,
            showDead: prefs.showDead,
            stats: prefs.stats
        )
        save(blob)
    }
}

// MARK: - LegacyBlob (migration v2)

/// Format de sauvegarde v2 (ancienne échelle à 17 niveaux).
/// Seuls showScore, showDead et stats sont lus pour la migration.
private struct LegacyBlob: Codable {
    let showScore: Bool
    let showDead: Bool
    let stats: [GameStat]

    enum CodingKeys: String, CodingKey {
        case showScore, showDead, stats
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        showScore = try c.decodeIfPresent(Bool.self, forKey: .showScore) ?? false
        showDead = try c.decodeIfPresent(Bool.self, forKey: .showDead) ?? false
        stats = try c.decodeIfPresent([GameStat].self, forKey: .stats) ?? []
    }
}
