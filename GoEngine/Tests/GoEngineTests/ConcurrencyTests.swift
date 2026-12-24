import XCTest
@testable import GoEngine
final class ConcurrencyTests: XCTestCase {
    func testCancelStopsSearch() {
        let token = CancelToken()
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.05) { token.cancel() }
        let res = search(Board(), SearchOptions(komi: 6.5, playouts: 100_000_000, timeMs: 20000, cancel: token))
        XCTAssertTrue(token.isCancelled)
        XCTAssertLessThan(res.playouts, 100_000_000)
        XCTAssertLessThan(res.ms, 5000)
    }
    func testParallelSearchesMatchSerial() {
        let moves = [pt(4, 4), pt(2, 2), pt(6, 2), pt(6, 6), pt(2, 6), pt(3, 5)]
        let run: @Sendable (Int) -> [Float] = { i in
            search(replay(moves).0, SearchOptions(komi: 6.5, playouts: 1000, timeMs: 60000, seed: UInt32(i + 1))).ownership
        }
        let serial = (0..<8).map(run)
        let matched = expectation(description: "identiques")
        matched.expectedFulfillmentCount = 8
        DispatchQueue.concurrentPerform(iterations: 8) { i in
            if run(i) == serial[i] { matched.fulfill() }
        }
        wait(for: [matched], timeout: 1)
    }
}
