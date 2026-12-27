// Mort-vivant : bensonAlive (vie inconditionnelle), sekiStones, deadStones.
// Port fidèle de engine.js.

// MARK: - bensonAlive

/// Algorithme de Benson : détecte les groupes vivant inconditionnellement.
/// Retourne l'ensemble des points (pierres) appartenant à des groupes vivants.
public func bensonAlive(_ board: Board, _ col: UInt8) -> Set<Int> {
    let c = board.c
    var groups: [Int: Group] = [:]
    var gid = [Int32](repeating: -1, count: cellCount)
    var regions: [(pts: [Int], nb: Set<Int>)] = []

    // Identifier les groupes de la couleur col
    for p in boardPoints {
        if c[p] != col || gid[p] >= 0 { continue }
        let g = groupOf(board, p)
        let id = groups.count
        for s in g.stones { gid[s] = Int32(id) }
        groups[id] = g
    }

    // Identifier les régions (points vides + pierres adverses connectées)
    var rid = [Int32](repeating: -1, count: cellCount)
    for p in boardPoints {
        if c[p] == col || rid[p] >= 0 { continue }
        var pts: [Int] = []
        var st = [p]
        let id = regions.count
        rid[p] = Int32(id)
        while !st.isEmpty {
            let q = st.removeLast()
            pts.append(q)
            for d in orthogonalSteps {
                let r = q + d
                if c[r] != col && c[r] != edgeCell && rid[r] < 0 {
                    rid[r] = Int32(id)
                    st.append(r)
                }
            }
        }
        var nb = Set<Int>()
        for q in pts {
            for d in orthogonalSteps {
                if c[q + d] == col {
                    nb.insert(Int(gid[q + d]))
                }
            }
        }
        regions.append((pts, nb))
    }

    var live = Set<Int>(regions.indices)
    var alive = Set<Int>(groups.keys)

    // Itération à point fixe : une région est vitale pour un groupe si
    // tous ses points sont soit occupés, soit des libertés de ce groupe.
    while true {
        // Retirer les régions qui bordent un groupe mort
        for i in Array(live) {
            if regions[i].nb.contains(where: { !alive.contains($0) }) {
                live.remove(i)
            }
        }
        // Compter les régions vitales par groupe vivant
        var vital: [Int: Int] = [:]
        for g in alive { vital[g] = 0 }
        for i in live {
            let r = regions[i]
            for g in r.nb {
                if !alive.contains(g) { continue }
                let libs = Set(groups[g]!.libs)
                if r.pts.allSatisfy({ q in c[q] != emptyCell || libs.contains(q) }) {
                    vital[g]! += 1
                }
            }
        }
        let next = Set(alive.filter { vital[$0]! >= 2 })
        if next.count == alive.count { break }
        alive = next
    }

    var res = Set<Int>()
    for g in alive {
        for s in groups[g]!.stones { res.insert(s) }
    }
    return res
}

// MARK: - sekiStones

/// Détecte les pierres en seki : points vides bordés par les deux couleurs
/// où jouer serait un self-atari pour les deux camps.
public func sekiStones(_ c: [UInt8]) -> Set<Int> {
    var b = Board()
    b.c = c
    var seki = Set<Int>()

    func selfAtari(_ p: Int, _ col: UInt8) -> Bool {
        b.c[p] = col
        var ok = true
        for i in 0..<4 where ok {
            let q = p + orthogonalSteps[i]
            if b.c[q] == 3 - col && countLibs(b, q, 1).count == 0 { ok = false }
        }
        let res = ok && countLibs(b, p, 2).count <= 1
        b.c[p] = emptyCell
        return res
    }

    for p in boardPoints {
        if c[p] != emptyCell { continue }
        var touch: UInt8 = 0
        for i in 0..<4 {
            let v = c[p + orthogonalSteps[i]]
            if v == blackStone || v == whiteStone { touch |= v }
        }
        if touch != 3 || !selfAtari(p, blackStone) || !selfAtari(p, whiteStone) { continue }
        for i in 0..<4 {
            let q = p + orthogonalSteps[i]
            if c[q] == blackStone || c[q] == whiteStone {
                for s in groupOf(b, q).stones { seki.insert(s) }
            }
        }
    }
    return seki
}

// MARK: - deadStones

/// Détermine les pierres mortes à partir de l'ownership estimé par les simulations.
/// Un groupe est mort s'il n'est pas vivant selon Benson ET si son ownership
/// moyen est nettement favorable à l'adversaire.
public func deadStones(_ board: Board, _ ownership: [Double]) -> Set<Int> {
    var dead = Set<Int>()
    var seen = Set<Int>()
    let safe: [Set<Int>?] = [nil, bensonAlive(board, blackStone), bensonAlive(board, whiteStone)]

    for p in boardPoints {
        let v = board.c[p]
        if (v != blackStone && v != whiteStone) || seen.contains(p) { continue }
        let g = groupOf(board, p)
        for s in g.stones { seen.insert(s) }
        var sum: Double = 0
        for s in g.stones { sum += ownership[s] }
        let avg = sum / Double(g.stones.count)
        if !safe[Int(v)]!.contains(p) && (v == blackStone ? avg < -0.3 : avg > 0.3) {
            for s in g.stones { dead.insert(s) }
        }
    }
    return dead
}
