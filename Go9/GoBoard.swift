import Foundation

/// Contenu d'une intersection.
nonisolated enum Stone: UInt8, Sendable {
    case empty, black, white

    var opponent: Stone {
        switch self {
        case .black: return .white
        case .white: return .black
        case .empty: return .empty
        }
    }
}

/// Décompte japonais : territoire + prisonniers, komi pour Blanc.
nonisolated struct FinalScore: Sendable {
    var territory: [Stone]       // à qui est chaque point de territoire (vide = neutre ou pierre vivante)
    var dead: Set<Int>           // pierres mortes, retirées sans avoir à les capturer
    var black: Double
    var white: Double
}

/// Plateau de Go : règles japonaises (territoire et prisonniers), ko simple, suicide interdit.
/// Les intersections sont repérées par un indice i = y * size + x.
nonisolated struct GoBoard: Sendable {
    let size: Int
    var komi: Double
    private(set) var cells: [Stone]
    private(set) var toPlay: Stone = .black
    private(set) var koPoint: Int? = nil
    private(set) var capturedByBlack = 0
    private(set) var capturedByWhite = 0
    private(set) var consecutivePasses = 0
    private(set) var lastMove: Int? = nil
    private let neighbors: [[Int]]
    private let diagonals: [[Int]]

    init(size: Int = 9, komi: Double = 6.5) {
        self.size = size
        self.komi = komi
        cells = Array(repeating: .empty, count: size * size)
        func around(_ i: Int, _ deltas: [(Int, Int)]) -> [Int] {
            let x = i % size, y = i / size
            return deltas.compactMap { dx, dy in
                let nx = x + dx, ny = y + dy
                return (0..<size).contains(nx) && (0..<size).contains(ny) ? ny * size + nx : nil
            }
        }
        neighbors = (0..<size * size).map { around($0, [(-1, 0), (1, 0), (0, -1), (0, 1)]) }
        diagonals = (0..<size * size).map { around($0, [(-1, -1), (1, -1), (-1, 1), (1, 1)]) }
    }

    var isGameOver: Bool { consecutivePasses >= 2 }

    func index(_ x: Int, _ y: Int) -> Int { y * size + x }

    subscript(x: Int, y: Int) -> Stone { cells[y * size + x] }

    /// Pierres de handicap (Noir) ; à partir de 2 pierres, Blanc joue en premier.
    mutating func setHandicap(_ stones: Int) {
        let lo = size >= 13 ? 3 : 2, hi = size - 1 - lo, mid = size / 2
        let spots = [(hi, lo), (lo, hi), (hi, hi), (lo, lo), (mid, mid)]
        for k in 0..<min(stones, spots.count) { cells[index(spots[k].0, spots[k].1)] = .black }
        if stones >= 2 { toPlay = .white }
    }

    /// Joue un coup pour `toPlay`. Renvoie false (et ne change rien) si le coup est illégal.
    @discardableResult
    mutating func play(_ i: Int) -> Bool {
        guard cells[i] == .empty, i != koPoint else { return false }
        let me = toPlay, opp = me.opponent
        cells[i] = me
        var captured: [Int] = []
        for n in neighbors[i] where cells[n] == opp {
            let g = group(at: n)
            if g.liberties == 0 {
                for s in g.stones { cells[s] = .empty }
                captured += g.stones
            }
        }
        let mine = group(at: i)
        if captured.isEmpty && mine.liberties == 0 {   // suicide
            cells[i] = .empty
            return false
        }
        koPoint = (captured.count == 1 && mine.stones.count == 1 && mine.liberties == 1) ? captured[0] : nil
        if me == .black { capturedByBlack += captured.count } else { capturedByWhite += captured.count }
        toPlay = opp
        consecutivePasses = 0
        lastMove = i
        return true
    }

    mutating func pass() {
        toPlay = toPlay.opponent
        koPoint = nil
        consecutivePasses += 1
        lastMove = nil
    }

    /// Chaîne contenant la pierre `start` et son nombre de libertés.
    func group(at start: Int) -> (stones: [Int], liberties: Int) {
        let color = cells[start]
        var visited = [Bool](repeating: false, count: cells.count)
        var stack = [start], stones: [Int] = [], liberties = 0
        visited[start] = true
        while let p = stack.popLast() {
            stones.append(p)
            for n in neighbors[p] where !visited[n] {
                if cells[n] == color { visited[n] = true; stack.append(n) }
                else if cells[n] == .empty { visited[n] = true; liberties += 1 }
            }
        }
        return (stones, liberties)
    }

    /// Pierres adverses que le dernier coup vient de mettre en atari (une seule liberté).
    func newAtaris(since previous: GoBoard) -> Set<Int> {
        guard let lastMove else { return [] }
        var stones = Set<Int>()
        for n in neighbors[lastMove] where cells[n] == toPlay && !stones.contains(n) {
            let chain = group(at: n)
            if chain.liberties == 1 && previous.group(at: n).liberties > 1 { stones.formUnion(chain.stones) }
        }
        return stones
    }

    /// Vrai œil (approximation classique) : à ne jamais remplir soi-même.
    func isEye(_ i: Int, for color: Stone) -> Bool {
        guard cells[i] == .empty else { return false }
        for n in neighbors[i] where cells[n] != color { return false }
        var enemyDiagonals = 0
        for d in diagonals[i] where cells[d] == color.opponent { enemyDiagonals += 1 }
        return neighbors[i].count < 4 ? enemyDiagonals == 0 : enemyDiagonals < 2
    }

    /// Zone vide contenant `start`, et les couleurs qui la bordent.
    private func emptyRegion(at start: Int, visited: inout [Bool]) -> (points: [Int], black: Bool, white: Bool) {
        var stack = [start], points: [Int] = [], black = false, white = false
        visited[start] = true
        while let p = stack.popLast() {
            points.append(p)
            for n in neighbors[p] {
                switch cells[n] {
                case .black: black = true
                case .white: white = true
                case .empty: if !visited[n] { visited[n] = true; stack.append(n) }
                }
            }
        }
        return (points, black, white)
    }

    /// Propriétaire de chaque intersection : pierres + zones vides entourées d'une seule couleur.
    func areaOwners() -> [Stone] {
        var owner = cells
        var visited = [Bool](repeating: false, count: cells.count)
        for i in cells.indices where cells[i] == .empty && !visited[i] {
            let region = emptyRegion(at: i, visited: &visited)
            if region.black != region.white {
                for p in region.points { owner[p] = region.black ? .black : .white }
            }
        }
        return owner
    }

    /// Pierres posées par Noir moins pierres posées par Blanc, prisonniers compris.
    /// Écart à l'aire moins cette différence = écart au territoire, prisonniers compris.
    var extraBlackStones: Int {
        var n = capturedByWhite - capturedByBlack
        for s in cells { if s == .black { n += 1 } else if s == .white { n -= 1 } }
        return n
    }

    /// Pierres des chaînes dont les intersections reviennent à l'adversaire, avec au moins cette certitude (0 à 1).
    func deadStones(ownership: [Float], certainty: Float) -> Set<Int> {
        var dead = Set<Int>()
        for i in cells.indices where cells[i] != .empty && !dead.contains(i) {
            let chain = group(at: i).stones
            let mean = chain.reduce(0) { $0 + ownership[$1] } / Float(chain.count)
            if (cells[i] == .black ? -mean : mean) > certainty { dead.formUnion(chain) }
        }
        return dead
    }

    /// Décompte japonais. `ownership` : à qui revient chaque intersection, de -1 (Blanc) à +1 (Noir).
    func finalScore(ownership: [Float]) -> FinalScore {
        func mean(_ points: [Int]) -> Float { points.reduce(0) { $0 + ownership[$1] } / Float(points.count) }
        func sign(_ s: Stone) -> Float { s == .black ? 1 : -1 }

        // 1. Une chaîne est morte quand ses intersections reviennent nettement à l'adversaire
        let dead = deadStones(ownership: ownership, certainty: 0.3)
        var clean = self
        for i in dead { clean.cells[i] = .empty }

        // 2. Le territoire, une fois les pierres mortes retirées
        var territory = [Stone](repeating: .empty, count: cells.count)
        var visited = [Bool](repeating: false, count: cells.count)
        for i in cells.indices where clean.cells[i] == .empty && !visited[i] {
            let region = clean.emptyRegion(at: i, visited: &visited)
            if region.black != region.white {
                // Entouré d'une seule couleur ; presque neutre = seki, qui ne vaut rien
                let owner: Stone = region.black ? .black : .white
                if mean(region.points) * sign(owner) > 0.3 { for p in region.points { territory[p] = owner } }
            } else {
                // Frontière restée ouverte : seulement les points sans ambiguïté
                for p in region.points where abs(ownership[p]) > 0.8 {
                    territory[p] = ownership[p] > 0 ? .black : .white
                }
            }
        }

        // 3. Territoire + prisonniers + pierres mortes adverses
        var black = Double(capturedByBlack), white = Double(capturedByWhite) + komi
        for s in territory { if s == .black { black += 1 } else if s == .white { white += 1 } }
        for i in dead { if cells[i] == .white { black += 1 } else { white += 1 } }
        return FinalScore(territory: territory, dead: dead, black: black, white: white)
    }

    /// Termine la partie au hasard (sans remplir ses propres yeux) et renvoie le propriétaire de chaque point.
    func playoutOwners(using rng: inout XorShift) -> [Stone] {
        var b = self
        let n = b.cells.count
        var limit = n * 3
        b.consecutivePasses = 0
        while !b.isGameOver && limit > 0 {
            limit -= 1
            let start = Int(rng.next() % UInt64(n))
            var played = false
            for k in 0..<n {
                let i = (start + k) % n
                if b.cells[i] == .empty && !b.isEye(i, for: b.toPlay) && b.play(i) { played = true; break }
            }
            if !played { b.pass() }
        }
        return b.areaOwners()
    }

    /// Avance de Noir, komi compris, si la partie finit avec ces propriétaires.
    func lead(owners: [Stone]) -> Double {
        var lead = -Double(extraBlackStones) - komi
        for s in owners { if s == .black { lead += 1 } else if s == .white { lead -= 1 } }
        return lead
    }
}

/// Générateur pseudo-aléatoire très rapide pour les simulations.
nonisolated struct XorShift: Sendable {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }
    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}
