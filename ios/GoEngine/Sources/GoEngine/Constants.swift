import Foundation

// Constantes, tables globales et horloge — port fidèle de engine.js

public let N = 9
public let W = N + 2
public let SIZE = W * W
public let PASS = 0
public let EMPTY: UInt8 = 0
public let BLACK: UInt8 = 1
public let WHITE: UInt8 = 2
public let EDGE: UInt8 = 3

public let DIRS = [1, -1, W, -W]
public let DIAG = [W + 1, W - 1, 1 - W, -1 - W]
public let CROSS = [(1, W), (-1, W), (1, -W), (-1, -W)]

// Les 81 points jouables du goban 9x9, dans l'ordre de parcours JS (y puis x).
public let POINTS: [Int] = {
    var pts: [Int] = []
    for y in 0..<N {
        for x in 0..<N {
            pts.append((y + 1) * W + x + 1)
        }
    }
    return pts
}()

// Table de Zobrist : xorshift32 semé à 0x9e3779b9, identique au JS.
// Les valeurs sont stockées en Int32 (bitPattern) pour correspondre à Int32Array.
public let ZOB: [Int32] = {
    var table = [Int32](repeating: 0, count: SIZE * 3)
    var s: UInt32 = 0x9e3779b9
    for i in 0..<table.count {
        s ^= s << 13
        s ^= s >> 17
        s ^= s << 5
        table[i] = Int32(bitPattern: s)
    }
    return table
}()

// --- Horloge injectable ---

nonisolated(unsafe) public var now: () -> Double = {
    Date().timeIntervalSince1970 * 1000.0
}

public func setClock(_ f: @escaping () -> Double) {
    now = f
}
