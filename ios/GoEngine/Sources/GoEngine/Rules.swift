// Règles du Go : comptage de libertés, groupes, captures, pose de pierre, ko, suicide.
// Port fidèle de engine.js, sans état global : appelable depuis plusieurs fils.

// MARK: - Group

/// Résultat de groupOf : couleur, pierres du groupe, libertés.
/// En JS c'est un objet { color, stones, libs } où stones et libs sont des Array.
public struct Group {
    public let color: UInt8
    public let stones: [Int]
    public let libs: [Int]
}

// MARK: - countLibs

struct Liberties {
    var count = 0
    var point = 0
    var size = 0
}
func countLibs(_ b: Board, _ p: Int, _ max: Int) -> Liberties {
    let col = b.c[p]
    var res = Liberties()
    var seen = Bits(1) &<< Bits(p)
    var todo = seen
    while todo != 0 {
        let q = low(todo)
        todo &= todo &- 1
        res.size += 1
        for i in 0..<4 {
            let r = q + step(i)
            let bit = Bits(1) &<< Bits(r)
            if seen & bit != 0 { continue }
            let v = b.c[r]
            if v == emptyCell {
                seen |= bit
                res.point = r
                res.count += 1
                if res.count >= max { return res }
            } else if v == col {
                seen |= bit
                todo |= bit
            }
        }
    }
    return res
}

// MARK: - groupOf

/// Remplit stones et libs du groupe contenant p par parcours en profondeur.
func groupOf(_ b: Board, _ p: Int) -> Group {
    let col = b.c[p]
    var stones: [Int] = []
    var libs: [Int] = []
    var seen = Bits(1) &<< Bits(p)
    var todo = [p]
    while let q = todo.popLast() {
        stones.append(q)
        for i in 0..<4 {
            let r = q + step(i)
            let bit = Bits(1) &<< Bits(r)
            if seen & bit != 0 { continue }
            let v = b.c[r]
            if v == emptyCell {
                seen |= bit
                libs.append(r)
            } else if v == col {
                seen |= bit
                todo.append(r)
            }
        }
    }
    return Group(color: col, stones: stones, libs: libs)
}

// MARK: - removeGroup

/// Retire le groupe contenant p du plateau, met à jour le hash Zobrist.
/// Retourne le nombre de pierres capturées.
func removeGroup(_ b: inout Board, _ p: Int) -> Int {
    let col = b.c[p]
    let z = Int(col) * cellCount
    var n = 0
    var todo = Bits(1) &<< Bits(p)
    b.c[p] = emptyCell
    b.hash ^= zobristTable[z + p]
    while todo != 0 {
        let q = low(todo)
        todo &= todo &- 1
        n += 1
        for i in 0..<4 {
            let r = q + step(i)
            if b.c[r] == col {
                b.c[r] = emptyCell
                b.hash ^= zobristTable[z + r]
                todo |= Bits(1) &<< Bits(r)
            }
        }
    }
    return n
}

// MARK: - play

/// Joue un coup. Retourne true si le coup est légal et a été joué.
/// Gère : passe, ko simple, capture, suicide interdit.
@discardableResult
public func play(_ b: inout Board, _ p: Int) -> Bool {
    let col = b.turn
    let opp: UInt8 = 3 - col
    if p == passMove {
        b.ko = 0
        b.passes += 1
        b.turn = opp
        b.last2 = b.last
        b.last = passMove
        b.moves += 1
        return true
    }
    if b.c[p] != emptyCell || p == b.ko { return false }
    b.c[p] = col
    var captured = 0
    var capPt = 0
    for i in 0..<4 {
        let q = p + orthogonalSteps[i]
        if b.c[q] == opp && countLibs(b, q, 1).count == 0 {
            captured += removeGroup(&b, q)
            capPt = q
        }
    }
    if captured == 0 && countLibs(b, p, 1).count == 0 {
        b.c[p] = emptyCell
        return false
    }
    b.hash ^= zobristTable[Int(col) * cellCount + p]
    b.ko = 0
    if captured == 1 {
        let l = countLibs(b, p, 2)
        if l.count == 1 && l.size == 1 { b.ko = capPt }
    }
    b.caps[Int(col)] += captured
    b.turn = opp
    b.last2 = b.last
    b.last = p
    b.passes = 0
    b.moves += 1
    return true
}

// MARK: - wouldBeLegal

/// Test rapide de légalité sans modifier le plateau.
public func wouldBeLegal(_ b: Board, _ p: Int, _ col: UInt8) -> Bool {
    if b.c[p] != emptyCell || p == b.ko { return false }
    for i in 0..<4 {
        let q = p + orthogonalSteps[i]
        let v = b.c[q]
        if v == emptyCell { return true }
        if v == edgeCell { continue }
        let l = countLibs(b, q, 2).count
        if v == col ? l >= 2 : l == 1 { return true }
    }
    return false
}

// MARK: - isEyeish

/// Détecte les points qui ressemblent à un œil pour la couleur col.
func isEyeish(_ b: Board, _ p: Int, _ col: UInt8) -> Bool {
    for i in 0..<4 {
        let v = b.c[p + orthogonalSteps[i]]
        if v != col && v != edgeCell { return false }
    }
    var bad = 0
    var edge = 0
    for i in 0..<4 {
        let v = b.c[p + diagonalSteps[i]]
        if v == edgeCell { edge = 1 }
        else if v == 3 - col { bad += 1 }
    }
    return bad + edge < 2
}

// MARK: - isSelfAtari

/// Détecte si jouer en p mettrait son propre groupe en atari.
func isSelfAtari(_ b: Board, _ p: Int, _ col: UInt8, _ scratch: inout Board) -> Bool {
    var empties = 0
    for i in 0..<4 {
        if b.c[p + orthogonalSteps[i]] == emptyCell { empties += 1 }
    }
    if empties >= 2 { return false }
    scratch.copyFrom(b)
    scratch.turn = col
    if !play(&scratch, p) { return true }
    let l = countLibs(scratch, p, 2)
    return l.count == 1 && l.size >= 2
}
