import Foundation

// Constantes, tables globales et horloge — port fidèle de engine.js
// Noms JS correspondants : N, W, SIZE, PASS, EMPTY, BLACK, WHITE, EDGE, puis DIRS, DIAG, CROSS, POINTS et ZOB.

public let gridSize = 9
public let rowStride = gridSize + 2
public let cellCount = rowStride * rowStride
public let passMove = 0
public let emptyCell: UInt8 = 0
public let blackStone: UInt8 = 1
public let whiteStone: UInt8 = 2
public let edgeCell: UInt8 = 3

public let orthogonalSteps = [1, -1, rowStride, -rowStride]
public let diagonalSteps = [rowStride + 1, rowStride - 1, 1 - rowStride, -1 - rowStride]
public let crossSteps = [(1, rowStride), (-1, rowStride), (1, -rowStride), (-1, -rowStride)]

// Les 81 points jouables du goban 9x9, dans l'ordre de parcours JS (y puis x).
public let boardPoints: [Int] = {
    var pts: [Int] = []
    for y in 0..<gridSize {
        for x in 0..<gridSize {
            pts.append((y + 1) * rowStride + x + 1)
        }
    }
    return pts
}()

// Table de Zobrist : xorshift32 semé à 0x9e3779b9, identique au JS.
// Les valeurs sont stockées en Int32 (bitPattern) pour correspondre à Int32Array.
public let zobristTable: [Int32] = {
    var table = [Int32](repeating: 0, count: cellCount * 3)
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
