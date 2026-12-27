// RNG déterministe (xorshift32), handicap et replay de parties.

// MARK: - makeRng

struct Rng {
    var s: UInt32
    init(_ seed: UInt32) { s = seed == 0 ? 1 : seed }
    @inline(__always) mutating func next() -> Double {
        s ^= s << 13
        s ^= s >> 17
        s ^= s << 5
        return Double(s) / 4294967296.0
    }
}
public func makeRng(_ seed: UInt32) -> () -> Double {
    var r = Rng(seed)
    return { r.next() }
}

// MARK: - handicapStones

/// Positions des pierres de handicap (coordonnées x, y sur le goban 9x9).
public let handicapStones: [Int: [(Int, Int)]] = [
    2: [(2, 6), (6, 2)],
    3: [(2, 6), (6, 2), (6, 6)],
    4: [(2, 2), (6, 2), (2, 6), (6, 6)],
    5: [(2, 2), (6, 2), (2, 6), (6, 6), (4, 4)],
    6: [(2, 2), (6, 2), (2, 6), (6, 6), (2, 4), (6, 4)],
    7: [(2, 2), (6, 2), (2, 6), (6, 6), (2, 4), (6, 4), (4, 4)],
    8: [(2, 2), (4, 2), (6, 2), (2, 4), (6, 4), (2, 6), (4, 6), (6, 6)],
    9: [(2, 2), (4, 2), (6, 2), (2, 4), (4, 4), (6, 4), (2, 6), (4, 6), (6, 6)]
]

// MARK: - placeHandicap

/// Place les pierres de handicap sur le plateau. Les blancs commencent.
public func placeHandicap(_ b: inout Board, _ n: Int) {
    let pts = handicapStones[n] ?? []
    for (x, y) in pts {
        let p = pt(x, y)
        b.c[p] = blackStone
        b.hash ^= zobristTable[Int(blackStone) * cellCount + p]
    }
    if !pts.isEmpty { b.turn = whiteStone }
}

// MARK: - replay

/// Rejoue une suite de coups depuis une nouvelle partie (avec handicap éventuel).
/// Retourne le plateau final et l'historique des hash Zobrist.
public func replay(_ moves: [Int], _ stones: Int = 0) -> (Board, Set<Int32>) {
    var b = Board()
    placeHandicap(&b, stones)
    var history = Set<Int32>([b.hash])
    for m in moves {
        if !play(&b, m) { play(&b, passMove) }
        history.insert(b.hash)
    }
    return (b, history)
}
