import Foundation
@preconcurrency import GoEngine

// MARK: - SendableBox

/// Wrapper `@unchecked Sendable` pour franchir les frontières de queue
/// avec des types GoEngine non-Sendable. Sûr ici car :
/// - la DispatchQueue du moteur est sérielle (un seul accès à la fois)
/// - les valeurs transportées sont des types valeur (structs, Array)
///   sans état mutable partagé
/// - le moteur GoEngine est documenté comme non thread-safe, même modèle
///   que le JS mono-threadé : une seule file d'exécution à la fois
private final class SendableBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

// MARK: - EngineClient

/// Client asynchrone du moteur GoEngine.
/// Équivalent du Web Worker dans web/app.js : les calculs tournent sur une
/// DispatchQueue dédiée (sérialisée, car le moteur n'est pas thread-safe,
/// comme le JS mono-threadé). Les réponses sont livrées sur la main queue.
///
/// Requêtes : id + kind ("analyse", "hint", "genmove"), miroir de ask() dans app.js.
/// Annulation : si l'état du jeu change (undo pendant la réflexion), le résultat
/// est ignoré côté appelant via la comparaison d'id.
final class EngineClient {
    private let queue = DispatchQueue(label: "RK.Go9.Engine", qos: .userInitiated)
    private let queueKey = DispatchSpecificKey<UInt8>()
    private var nextId: Int = 0

    init() {
        queue.setSpecific(key: queueKey, value: 1)
    }

    /// Exécute un bloc sur la queue moteur de manière synchrone.
    ///
    /// NÉCESSAIRE : le moteur GoEngine utilise des variables globales scratch
    /// (`mark`, `stack`, `stamp`, `lastLib`, `groupSize`...) non thread-safe.
    /// Tous les appels moteur — y compris `replay()`, `deadStones()`,
    /// `territoryScore()`, `play()`, `wouldBeLegal()` appelés directement
    /// depuis le main thread — doivent passer par cette queue pour éviter
    /// les courses de données avec les recherches MCTS en arrière-plan.
    ///
    /// Si déjà sur la queue moteur, exécute directement (évite le deadlock).
    func sync<T>(_ block: () -> T) -> T {
        if DispatchQueue.getSpecific(key: queueKey) != nil {
            return block()
        }
        return queue.sync { block() }
    }

    /// Graine RNG : miroir de `(Date.now() & 0xffffff) | 1` dans app.js.
    private func makeSeed() -> UInt32 {
        let ms = Int64(Date().timeIntervalSince1970 * 1000)
        return UInt32(ms & 0xffffff) | 1
    }

    /// Requête de coup du moteur (genmove).
    func genmove(moves: [Int], komi: Double, level: Int, stones: Int,
                 completion: @escaping (GenmoveResult) -> Void) {
        nextId += 1
        let requestBox = SendableBox(AnswerRequest(
            kind: "genmove",
            moves: moves,
            komi: komi,
            level: level,
            stones: stones,
            seed: makeSeed()
        ))
        let completionBox = SendableBox(completion)
        queue.async {
            let result = answer(requestBox.value, quick: false)
            let resultBox = SendableBox(result)
            DispatchQueue.main.async {
                guard case .move(let genmoveResult) = resultBox.value else { return }
                completionBox.value(genmoveResult)
            }
        }
    }

    /// Requête d'analyse (ownership pour l'affichage du score / pierres mortes).
    func analyse(moves: [Int], komi: Double, stones: Int,
                 completion: @escaping ([Float]) -> Void) {
        nextId += 1
        let requestBox = SendableBox(AnswerRequest(
            kind: "analyse",
            moves: moves,
            komi: komi,
            stones: stones,
            seed: makeSeed()
        ))
        let completionBox = SendableBox(completion)
        queue.async {
            let result = answer(requestBox.value, quick: false)
            let resultBox = SendableBox(result)
            DispatchQueue.main.async {
                guard case .analyse(let ownership) = resultBox.value else { return }
                completionBox.value(ownership)
            }
        }
    }

    /// Requête de conseil (hint) : coup suggéré avec raison et chances.
    func hint(moves: [Int], komi: Double, stones: Int,
              completion: @escaping (GenmoveResult) -> Void) {
        nextId += 1
        let requestBox = SendableBox(AnswerRequest(
            kind: "hint",
            moves: moves,
            komi: komi,
            stones: stones,
            seed: makeSeed()
        ))
        let completionBox = SendableBox(completion)
        queue.async {
            let result = answer(requestBox.value, quick: false)
            let resultBox = SendableBox(result)
            DispatchQueue.main.async {
                guard case .move(let genmoveResult) = resultBox.value else { return }
                completionBox.value(genmoveResult)
            }
        }
    }
}
