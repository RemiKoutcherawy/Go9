// Règles du Go : comptage de libertés, groupes, captures, pose de pierre, ko, suicide.
// Port fidèle de engine.js — utilise l'état scratch global (mark, stack, stamp, lastLib, groupSize).

// MARK: - Group

/// Résultat de groupOf : couleur, pierres du groupe, libertés.
/// En JS c'est un objet { color, stones, libs } où stones et libs sont des Array.
public struct Group {
    public let color: UInt8
    public let stones: [Int]
    public let libs: [Int]
}

// MARK: - countLibs

/// Compte les libertés du groupe contenant p, jusqu'à max.
/// Effet de bord : met à jour les globales lastLib et groupSize (comme en JS).
func countLibs(_ b: Board, _ p: Int, _ max: Int) -> Int {
    let col = b.c[p]
    let s = nextStamp()
    var sp = 0
    var libs = 0
    groupSize = 0
    stack[sp] = Int16(p)
    sp += 1
    mark[p] = s
    while sp > 0 {
        sp -= 1
        let q = Int(stack[sp])
        groupSize += 1
        for i in 0..<4 {
            let r = q + DIRS[i]
            if mark[r] == s { continue }
            let v = b.c[r]
            if v == EMPTY {
                mark[r] = s
                lastLib = r
                libs += 1
                if libs >= max { return libs }
            } else if v == col {
                mark[r] = s
                stack[sp] = Int16(r)
                sp += 1
            }
        }
    }
    return libs
}

// MARK: - groupOf

/// Remplit stones et libs du groupe contenant p par parcours en profondeur.
func groupOf(_ b: Board, _ p: Int) -> Group {
    let col = b.c[p]
    let s = nextStamp()
    var stones: [Int] = []
    var libs: [Int] = []
    var sp = 0
    stack[sp] = Int16(p)
    sp += 1
    mark[p] = s
    while sp > 0 {
        sp -= 1
        let q = Int(stack[sp])
        stones.append(q)
        for i in 0..<4 {
            let r = q + DIRS[i]
            if mark[r] == s { continue }
            let v = b.c[r]
            if v == EMPTY {
                mark[r] = s
                libs.append(r)
            } else if v == col {
                mark[r] = s
                stack[sp] = Int16(r)
                sp += 1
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
    let z = Int(col) * SIZE
    var sp = 0
    var n = 0
    stack[sp] = Int16(p)
    sp += 1
    b.c[p] = EMPTY
    b.hash ^= ZOB[z + p]
    while sp > 0 {
        sp -= 1
        let q = Int(stack[sp])
        n += 1
        for i in 0..<4 {
            let r = q + DIRS[i]
            if b.c[r] == col {
                b.c[r] = EMPTY
                b.hash ^= ZOB[z + r]
                stack[sp] = Int16(r)
                sp += 1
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
    if p == PASS {
        b.ko = 0
        b.passes += 1
        b.turn = opp
        b.last2 = b.last
        b.last = PASS
        b.moves += 1
        return true
    }
    if b.c[p] != EMPTY || p == b.ko { return false }
    b.c[p] = col
    var captured = 0
    var capPt = 0
    for i in 0..<4 {
        let q = p + DIRS[i]
        if b.c[q] == opp && countLibs(b, q, 1) == 0 {
            captured += removeGroup(&b, q)
            capPt = q
        }
    }
    if captured == 0 && countLibs(b, p, 1) == 0 {
        b.c[p] = EMPTY
        return false
    }
    b.hash ^= ZOB[Int(col) * SIZE + p]
    b.ko = 0
    if captured == 1 && countLibs(b, p, 2) == 1 && groupSize == 1 {
        b.ko = capPt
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
    if b.c[p] != EMPTY || p == b.ko { return false }
    for i in 0..<4 {
        let q = p + DIRS[i]
        let v = b.c[q]
        if v == EMPTY { return true }
        if v == EDGE { continue }
        let l = countLibs(b, q, 2)
        if v == col ? l >= 2 : l == 1 { return true }
    }
    return false
}

// MARK: - isEyeish

/// Détecte les points qui ressemblent à un œil pour la couleur col.
func isEyeish(_ b: Board, _ p: Int, _ col: UInt8) -> Bool {
    for i in 0..<4 {
        let v = b.c[p + DIRS[i]]
        if v != col && v != EDGE { return false }
    }
    var bad = 0
    var edge = 0
    for i in 0..<4 {
        let v = b.c[p + DIAG[i]]
        if v == EDGE { edge = 1 }
        else if v == 3 - col { bad += 1 }
    }
    return bad + edge < 2
}

// MARK: - isSelfAtari

/// Détecte si jouer en p mettrait son propre groupe en atari.
func isSelfAtari(_ b: Board, _ p: Int, _ col: UInt8, _ scratch: inout Board) -> Bool {
    var empties = 0
    for i in 0..<4 {
        if b.c[p + DIRS[i]] == EMPTY { empties += 1 }
    }
    if empties >= 2 { return false }
    scratch.copyFrom(b)
    scratch.turn = col
    if !play(&scratch, p) { return true }
    return countLibs(scratch, p, 2) == 1 && groupSize >= 2
}
