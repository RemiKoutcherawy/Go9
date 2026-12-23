// MCTS : arbre de recherche, selection, expansion, playouts, backpropagation.
// Port fidèle de engine.js. Les nœuds sont stockés dans un arena [Node] avec des indices
// (pas de classe en Swift) — l'ordre d'itération et les calculs sont identiques au JS.

import Foundation

// MARK: - Node

/// Nœud de l'arbre MCTS. En JS c'est une classe avec références parent/enfants ;
/// en Swift on utilise un arena [Node] et des indices pour rester sans classe.
public struct Node {
    var move: Int
    var color: UInt8
    var parent: Int              // -1 pour la racine
    var children: [Int]?         // nil = pas encore étendu
    var n = 0                    // visites
    var w = 0                    // victoires
    var rn = 0                   // visites AMAF (RAVE)
    var rw = 0                   // victoires AMAF
    var pn = 0                   // prior visits
    var pw = 0.0                 // prior wins
    var kn: SuggestResult?       // connaissances (seulement sur la racine)
}

// MARK: - SearchOptions / SearchResult

public struct SearchOptions {
    public var komi: Double = 0
    public var playouts: Int = 5000
    public var timeMs: Double = 5000
    public var seed: UInt32 = 12345
    public var history: Set<Int32>? = nil
    public var knowledge: Bool = true

    public init(komi: Double = 0, playouts: Int = 5000, timeMs: Double = 5000,
                seed: UInt32 = 12345, history: Set<Int32>? = nil, knowledge: Bool = true) {
        self.komi = komi
        self.playouts = playouts
        self.timeMs = timeMs
        self.seed = seed
        self.history = history
        self.knowledge = knowledge
    }
}

public struct SearchResult {
    public let nodes: [Node]
    public let rootIndex: Int
    public let ownership: [Float]
    public let playouts: Int
    public let ms: Double
}

// MARK: - prior

/// Prior pour un coup : valeur initiale et poids, influencés par les connaissances
/// (suggest), la tactique, la position sur le goban et la proximité du dernier coup.
func prior(_ b: Board, _ p: Int, _ col: UInt8, _ scratch: inout Board,
           _ tacSet: Set<Int>, _ kn: SuggestResult?) -> (Double, Int) {
    if p == PASS {
        return b.moves > 30 ? (0.5, 10) : (0.1, 20)
    }
    if let kn = kn, let k = kn.map[p] {
        return (k.value, k.weight)
    }
    if let kn = kn, kn.pen[p] != nil {
        return (0.08, 40)
    }
    var v = 0.5
    var wgt = 10
    if tacSet.contains(p) { v = 0.9; wgt = 30 }
    if isSelfAtari(b, p, col, &scratch) { v = 0.1; wgt = 30 }
    let x = px(p), y = py(p)
    let line = min(x, y, N - 1 - x, N - 1 - y)
    if line == 0 && b.moves < 20 { v -= 0.15; wgt += 10 }
    if b.last > PASS {
        let d = abs(px(b.last) - x) + abs(py(b.last) - y)
        if d <= 2 { v += 0.1; wgt += 5 }
    }
    return (max(0.02, min(0.98, v)), wgt)
}

// MARK: - expand

/// Étend un nœud : crée tous les coups légaux comme enfants, avec leurs priors.
func expand(_ nodes: inout [Node], _ nodeIdx: Int, _ b: Board, _ scratch: inout Board,
            _ history: Set<Int32>?, _ kn: SuggestResult?) {
    let col = b.turn
    var tacOut: [Int] = []
    tacticalMoves(b, &tacOut)
    let tacSet = Set(tacOut)

    var childIndices: [Int] = []

    for p in POINTS {
        if !wouldBeLegal(b, p, col) || isEyeish(b, p, col) { continue }
        // À la racine, éviter les répétitions de position (ko, superko)
        if history != nil && nodes[nodeIdx].parent == -1 {
            scratch.copyFrom(b)
            if !play(&scratch, p) || history!.contains(scratch.hash) { continue }
        }
        let (pv, pw) = prior(b, p, col, &scratch, tacSet, kn)
        let childIdx = nodes.count
        nodes.append(Node(move: p, color: col, parent: nodeIdx, children: nil))
        nodes[childIdx].pn = pw
        nodes[childIdx].pw = pv * Double(pw)
        childIndices.append(childIdx)
    }

    // Le coup "passe" est toujours un enfant possible
    let (pv, pw) = prior(b, PASS, col, &scratch, tacSet, kn)
    let passIdx = nodes.count
    nodes.append(Node(move: PASS, color: col, parent: nodeIdx, children: nil))
    nodes[passIdx].pn = pw
    nodes[passIdx].pw = pv * Double(pw)
    childIndices.append(passIdx)

    nodes[nodeIdx].children = childIndices
}

// MARK: - selectChild

/// Sélectionne le meilleur enfant selon la formule UCT + RAVE.
/// En cas d'égalité, le premier rencontré gagne (comme en JS avec `>` strict).
func selectChild(_ nodes: [Node], _ nodeIdx: Int) -> Int {
    let node = nodes[nodeIdx]
    var best = -1
    var bv = -1.0
    let logn = log(Double(node.n + 1))
    for chIdx in node.children! {
        let ch = nodes[chIdx]
        let n = Double(ch.n + ch.pn)
        let val = n > 0 ? (Double(ch.w) + ch.pw) / n : 0.5
        let beta = Double(ch.rn) / (Double(ch.rn) + n + Double(ch.rn) * n / 3000.0 + 1e-9)
        let rv = ch.rn > 0 ? Double(ch.rw) / Double(ch.rn) : 0.5
        let v = (1 - beta) * val + beta * rv + 0.15 * sqrt(logn / Double(ch.n + 1))
        if v > bv { bv = v; best = chIdx }
    }
    return best
}

// MARK: - tacticalMoves

/// Coups tactiques autour du dernier coup joué : captures et sauvegardes en atari.
func tacticalMoves(_ b: Board, _ out: inout [Int]) {
    let col = b.turn
    let opp: UInt8 = 3 - col
    out.removeAll()
    if b.last <= PASS { return }
    // Captures : les groupes adverses en atari adjacents au dernier coup
    for i in -1..<4 {
        let q = i < 0 ? b.last : b.last + DIRS[i]
        if b.c[q] == opp && countLibs(b, q, 2) == 1 {
            out.append(lastLib)
        }
    }
    // Sauvegardes : nos groupes en atari adjacents au dernier coup
    for i in 0..<4 {
        let q = b.last + DIRS[i]
        if b.c[q] != col || countLibs(b, q, 2) != 1 { continue }
        let g = groupOf(b, q)
        let esc = g.libs[0]
        // Capturer les pierres adverses en atari adjacentes au groupe
        for s in g.stones {
            for j in 0..<4 {
                let r = s + DIRS[j]
                if b.c[r] == opp && countLibs(b, r, 2) == 1 {
                    out.append(lastLib)
                }
            }
        }
        // Étendre si la fuite donne au moins 2 nouvelles libertés
        var gain = 0
        for j in 0..<4 {
            if b.c[esc + DIRS[j]] == EMPTY { gain += 1 }
        }
        if gain >= 2 { out.append(esc) }
    }
}

// MARK: - playoutMove

/// Choisit un coup pour le playout : tactique d'abord, sinon aléatoire
/// (en évitant les yeux et les self-ataris).
func playoutMove(_ b: Board, _ rng: () -> Double, _ scratch: inout Board) -> Int {
    let col = b.turn
    tacticalMoves(b, &tacBuf)
    for i in 0..<tacBuf.count {
        if wouldBeLegal(b, tacBuf[i], col) && !isSelfAtari(b, tacBuf[i], col, &scratch) {
            return tacBuf[i]
        }
    }
    let start = Int(rng() * 81.0)
    for k in 0..<81 {
        let p = POINTS[(start + k) % 81]
        if b.c[p] != EMPTY || isEyeish(b, p, col) || !wouldBeLegal(b, p, col) { continue }
        if isSelfAtari(b, p, col, &scratch) && rng() < 0.9 { continue }
        return p
    }
    return PASS
}

// MARK: - areaOwner

/// Détermine le propriétaire de chaque point à la fin d'un playout :
/// les pierres gardent leur couleur, les points vides sont attribués
/// selon les couleurs adjacentes.
func areaOwner(_ b: Board, _ own: inout [UInt8]) {
    for p in POINTS {
        let v = b.c[p]
        if v == BLACK || v == WHITE {
            own[p] = v
            continue
        }
        var bl = false, wh = false
        for i in 0..<4 {
            let n = b.c[p + DIRS[i]]
            if n == BLACK { bl = true }
            else if n == WHITE { wh = true }
        }
        own[p] = bl && !wh ? BLACK : wh && !bl ? WHITE : EMPTY
    }
}

// MARK: - playout

/// Joue une partie complète aléatoire depuis la position actuelle.
/// Met à jour amaf (All-Moves-As-First) et own (propriétaire de chaque point).
func playout(_ b: inout Board, _ rng: () -> Double, _ scratch: inout Board,
             _ amaf: inout [UInt8], _ own: inout [UInt8]) {
    var limit = 200
    while b.passes < 2 && limit > 0 {
        limit -= 1
        let col = b.turn
        let p = playoutMove(b, rng, &scratch)
        if p != PASS && amaf[p] == 0 { amaf[p] = col }
        if !play(&b, p) { play(&b, PASS) }
    }
    areaOwner(b, &own)
}

// MARK: - japaneseScore

/// Décompte japonais d'une simulation, rapporté à la position de départ :
/// un point vide au départ compte pour celui qui le possède à la fin ;
/// une pierre de départ prise donne un prisonnier à l'adversaire et son point
/// à qui le possède.
func japaneseScore(_ rootC: [UInt8], _ capDiff: Int, _ own: [UInt8]) -> Double {
    var s = Double(capDiff)
    for p in POINTS {
        let r = rootC[p]
        let o = own[p]
        let v: Double = o == BLACK ? 1 : o == WHITE ? -1 : 0
        if r == EMPTY {
            s += v
        } else if o != r {
            s += v + (r == BLACK ? -1 : 1)
        }
    }
    return s
}

// MARK: - search

/// Recherche MCTS principale. Retourne l'arbre, l'ownership moyen,
/// le nombre de playouts effectués et le temps écoulé.
public func search(_ root0: Board, _ opts: SearchOptions) -> SearchResult {
    let komi = opts.komi
    let playouts = opts.playouts
    let timeLimit = opts.timeMs
    let rng = makeRng(opts.seed)
    let history = opts.history

    var b = Board()
    var scratch = Board()
    var amaf = [UInt8](repeating: 0, count: SIZE)
    var own = [UInt8](repeating: 0, count: SIZE)
    var ownSum = [Double](repeating: 0, count: SIZE)

    var nodes = [Node]()
    let rootIndex = 0
    nodes.append(Node(move: PASS, color: 3 - root0.turn, parent: -1, children: nil))

    let t0 = now()
    var path: [Int] = []
    let capDiff = root0.caps[Int(BLACK)] - root0.caps[Int(WHITE)]
    var done = 0

    // Connaissances statiques sur la position racine
    let rootKn = opts.knowledge ? suggest(root0) : nil
    nodes[rootIndex].kn = rootKn
    expand(&nodes, rootIndex, root0, &scratch, history, rootKn)

    while done < playouts && (done % 64 != 0 || now() - t0 < timeLimit) {
        b.copyFrom(root0)
        amaf = [UInt8](repeating: 0, count: SIZE)
        path.removeAll()
        var nodeIdx = rootIndex
        path.append(nodeIdx)

        // --- Selection : descendre l'arbre jusqu'à une feuille ---
        while nodes[nodeIdx].children != nil && !nodes[nodeIdx].children!.isEmpty {
            nodeIdx = selectChild(nodes, nodeIdx)
            let move = nodes[nodeIdx].move
            if !play(&b, move) { play(&b, PASS) }
            if move != PASS && amaf[move] == 0 { amaf[move] = nodes[nodeIdx].color }
            path.append(nodeIdx)
            if b.passes >= 2 { break }
        }

        // --- Expansion : étendre la feuille si elle a été visitée au moins 2 fois ---
        if b.passes < 2 && nodes[nodeIdx].n >= 2 && nodes[nodeIdx].children == nil {
            let kn = (rootKn != nil && nodes[nodeIdx].parent == rootIndex) ? suggest(b) : nil
            expand(&nodes, nodeIdx, b, &scratch, nil, kn)
            if let children = nodes[nodeIdx].children, !children.isEmpty {
                nodeIdx = selectChild(nodes, nodeIdx)
                let move = nodes[nodeIdx].move
                if !play(&b, move) { play(&b, PASS) }
                if move != PASS && amaf[move] == 0 { amaf[move] = nodes[nodeIdx].color }
                path.append(nodeIdx)
            }
        }

        // --- Play-out : simulation aléatoire jusqu'à la fin ---
        playout(&b, rng, &scratch, &amaf, &own)

        // --- Évaluation du résultat ---
        let score = japaneseScore(root0.c, capDiff, own) - komi
        for p in POINTS {
            ownSum[p] += own[p] == BLACK ? 1 : own[p] == WHITE ? -1 : 0
        }
        let winner: UInt8 = score > 0 ? BLACK : WHITE

        // --- Backpropagation : remonter le chemin et mettre à jour les stats ---
        for ndIdx in path {
            nodes[ndIdx].n += 1
            if nodes[ndIdx].color == winner { nodes[ndIdx].w += 1 }
            guard let children = nodes[ndIdx].children else { continue }
            for chIdx in children {
                let ch = nodes[chIdx]
                if ch.move == PASS || amaf[ch.move] != ch.color { continue }
                nodes[chIdx].rn += 1
                if ch.color == winner { nodes[chIdx].rw += 1 }
            }
        }
        done += 1
    }

    // Ownership moyen sur tous les playouts (Float32 comme en JS)
    var ownership = [Float](repeating: 0, count: SIZE)
    for p in POINTS {
        ownership[p] = Float(ownSum[p] / Double(max(1, done)))
    }

    return SearchResult(
        nodes: nodes,
        rootIndex: rootIndex,
        ownership: ownership,
        playouts: done,
        ms: now() - t0
    )
}

// MARK: - estimateOwnership

/// Estime l'ownership d'une position en relançant une recherche.
/// Après deux passes, on remet passes à 0 pour que la recherche ne s'arrête pas aussitôt.
public func estimateOwnership(_ board: Board, _ opts: SearchOptions) -> [Float] {
    var b = board
    b.passes = 0
    return search(b, opts).ownership
}
