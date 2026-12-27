// Board : struct Swift à sémantique de valeur, miroir de la classe Board JS.
// En JS, clone() crée une copie profonde ; en Swift, l'affectation d'une struct
// copie déjà toutes les propriétés (y compris le tableau c qui est un value type).

public struct Board {
    public var c = [UInt8](repeating: edgeCell, count: cellCount)
    public var ko = 0
    public var turn: UInt8 = blackStone
    public var caps = [0, 0, 0]
    public var hash: Int32 = 0
    public var last = 0
    public var last2 = 0
    public var passes = 0
    public var moves = 0

    public init() {
        for p in boardPoints {
            c[p] = emptyCell
        }
    }

    public mutating func copyFrom(_ o: Board) {
        c = o.c
        ko = o.ko
        turn = o.turn
        caps[1] = o.caps[1]
        caps[2] = o.caps[2]
        hash = o.hash
        last = o.last
        last2 = o.last2
        passes = o.passes
        moves = o.moves
    }

    /// Équivalent de clone() en JS. Avec une struct Swift, `let b2 = b1` suffit,
    /// mais on garde la méthode pour la lisibilité du portage.
    public func clone() -> Board {
        return self
    }
}

// --- Conversion coordonnées <-> index de point ---

public func pt(_ x: Int, _ y: Int) -> Int {
    return (y + 1) * rowStride + x + 1
}

public func px(_ p: Int) -> Int {
    return p % rowStride - 1
}

public func py(_ p: Int) -> Int {
    return p / rowStride - 1
}
