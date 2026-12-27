// Lecture tactique : captureMove, escapeMove, tactical (échelles, captures).
// budget limite le nombre de nœuds explorés.
// Port fidèle de engine.js.

// MARK: - TacticalResult

public struct TacticalResult {
    /// "safe", "unsettled" ou "dead"
    public let status: String
    /// Coup d'attaque (capture), 0 si aucun
    public let attack: Int
    /// Coup de défense (fuite), 0 si aucun
    public let defend: Int
}

// MARK: - captureMove

/// Cherche un coup qui capture le groupe en p.
/// Retourne le coup capturant, ou 0 si aucun.
/// Décrémente budget à chaque nœud exploré.
func captureMove(_ b: Board, _ p: Int, _ depth: Int, _ budget: inout Int) -> Int {
    let libs = countLibs(b, p, 3)
    let lib = libs.point
    if libs.count == 1 {
        return wouldBeLegal(b, lib, b.turn) ? lib : 0
    }
    if libs.count > 2 || depth <= 0 { return 0 }
    budget -= 1
    if budget < 0 { return 0 }

    for m in groupOf(b, p).libs {
        var t = b
        if !play(&t, m) || t.c[p] == emptyCell { continue }
        if escapeMove(t, p, depth - 1, &budget) == 0 { return m }
    }
    return 0
}

// MARK: - escapeMove

/// Cherche un coup qui sauve le groupe en p.
/// Retourne -1 si le groupe est déjà sauf (>= 3 libertés),
/// 0 si le groupe est mort, ou le coup de fuite.
func escapeMove(_ b: Board, _ p: Int, _ depth: Int, _ budget: inout Int) -> Int {
    let col = b.c[p]
    let g = groupOf(b, p)
    if g.libs.count >= 3 || depth <= 0 { return -1 }
    budget -= 1
    if budget < 0 { return -1 }

    var cands = g.libs
    for s in g.stones {
        for d in orthogonalSteps {
            if b.c[s + d] != 3 - col { continue }
            let l = countLibs(b, s + d, 2)
            if l.count == 1 { cands.append(l.point) }
        }
    }
    for m in cands {
        var t = b
        if !play(&t, m) || t.c[p] == emptyCell { continue }
        let l = countLibs(t, p, 3).count
        if l >= 3 || (l == 2 && captureMove(t, p, depth - 1, &budget) == 0) { return m }
    }
    return 0
}

// MARK: - tactical

/// Analyse tactique d'un groupe : est-il sauf, indécis, ou mort ?
/// Si le groupe a >= 4 libertés, il est sûr sans lecture.
/// Sinon, on cherche une capture (attaque) puis une défense.
public func tactical(_ b: Board, _ p: Int) -> TacticalResult {
    let col = b.c[p]
    if countLibs(b, p, 4).count >= 4 {
        return TacticalResult(status: "safe", attack: 0, defend: 0)
    }
    var a = b
    a.ko = b.turn == 3 - col ? b.ko : 0
    a.turn = 3 - col
    var budget = 400
    let attack = captureMove(a, p, 30, &budget)
    if attack == 0 {
        return TacticalResult(status: "safe", attack: 0, defend: 0)
    }
    var d = b
    d.ko = b.turn == col ? b.ko : 0
    d.turn = col
    budget = 400
    let defend = escapeMove(d, p, 30, &budget)
    return TacticalResult(
        status: defend != 0 ? "unsettled" : "dead",
        attack: attack,
        defend: defend > 0 ? defend : 0
    )
}
