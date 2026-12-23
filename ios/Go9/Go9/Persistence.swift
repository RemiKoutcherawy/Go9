import Foundation
@preconcurrency import GoEngine

// MARK: - Persistence

/// Sauvegarde/chargement local, équivalent de localStorage dans web/app.js.
/// Utilise UserDefaults avec la même clé "go9.v2" et le même format JSON.
enum Persistence {
    static let key = "go9.v2"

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
    static func loadPrefs() -> GamePrefs {
        guard let blob = load() else {
            return GamePrefs(
                level: LEVEL_START,
                showScore: false,
                showDead: false,
                stats: [],
                game: nil
            )
        }
        let level = max(LEVEL_FLOOR, min(LEVEL_CEIL, blob.level))
        return GamePrefs(
            level: level,
            showScore: blob.showScore,
            showDead: blob.showDead,
            stats: blob.stats,
            game: blob.game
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
            game: gameToSave,
            showScore: prefs.showScore,
            showDead: prefs.showDead,
            stats: prefs.stats
        )
        save(blob)
    }
}
