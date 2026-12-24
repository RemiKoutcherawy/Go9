import Foundation
@preconcurrency import GoEngine
private final class SendableBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}
final class EngineClient {
    private let queue = DispatchQueue(label: "RK.Go9.Engine", qos: .userInitiated)
    private var background: CancelToken?
    func cancelBackground() {
        background?.cancel()
        background = nil
    }
    func genmove(moves: [Int], komi: Double, level: Int, stones: Int,
                 completion: @escaping (GenmoveResult) -> Void) {
        cancelBackground()
        ask(AnswerRequest(kind: "genmove", moves: moves, komi: komi, level: level,
                          stones: stones, seed: makeSeed())) { result in
            if case .move(let move) = result { completion(move) }
        }
    }
    func hint(moves: [Int], komi: Double, stones: Int,
              completion: @escaping (GenmoveResult) -> Void) {
        cancelBackground()
        ask(AnswerRequest(kind: "hint", moves: moves, komi: komi,
                          stones: stones, seed: makeSeed())) { result in
            if case .move(let move) = result { completion(move) }
        }
    }
    func analyse(moves: [Int], komi: Double, stones: Int, inBackground: Bool,
                 completion: @escaping ([Float]) -> Void) {
        cancelBackground()
        let token = inBackground ? CancelToken() : nil
        background = token
        ask(AnswerRequest(kind: "analyse", moves: moves, komi: komi, stones: stones,
                          seed: makeSeed(), cancel: token)) { result in
            if case .analyse(let ownership) = result { completion(ownership) }
        }
    }
    private func ask(_ request: AnswerRequest, _ completion: @escaping (AnswerResult) -> Void) {
        let requestBox = SendableBox(request)
        let completionBox = SendableBox(completion)
        queue.async {
            if requestBox.value.cancel?.isCancelled == true { return }
            let resultBox = SendableBox(answer(requestBox.value, quick: false))
            DispatchQueue.main.async {
                if requestBox.value.cancel?.isCancelled == true { return }
                completionBox.value(resultBox.value)
            }
        }
    }
    private func makeSeed() -> UInt32 {
        let ms = Int64(Date().timeIntervalSince1970 * 1000)
        return UInt32(ms & 0xffffff) | 1
    }
}
