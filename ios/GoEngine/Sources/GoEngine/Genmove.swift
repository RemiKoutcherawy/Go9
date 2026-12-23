// genmove : choix du coup final à partir des résultats MCTS.
// Inclut : urgentReply (réponse à une passe), safeUrgent (capture sûre),
// gestion du temperament (temp), blunder, abandon (resign).
// Port fidèle de engine.js.

import Foundation

// MARK: - Constantes de force

/// Forces de jeu : simulations par coup, part de hasard (temp), probabilité de blunder.
public struct Strength: Sendable {
    public let playouts: Int
    public let temp: Double
    public let blunder: Double
}

public let STRENGTHS = [
    Strength(playouts: 300, temp: 2, blunder: 0.24),
    Strength(playouts: 500, temp: 1.2, blunder: 0.12),
    Strength(playouts: 800, temp: 0.6, blunder: 0.04),
    Strength(playouts: 1500, temp: 0, blunder: 0),
    Strength(playouts: 3000, temp: 0, blunder: 0),
    Strength(playouts: 6000, temp: 0, blunder: 0),
    Strength(playouts: 15000, temp: 0, blunder: 0),
    Strength(playouts: 50000, temp: 0, blunder: 0)
]

public let MOVE_TIME = 5000.0

public func strengthOf(_ i: Int) -> Strength {
    return STRENGTHS[max(0, min(STRENGTHS.count - 1, i))]
}

// MARK: - Constantes d'abandon

public let RESIGN_MOVES = 30
public let RESIGN_WINRATE = 0.2
public let RESIGN_MARGIN = 10.0

// MARK: - GenmoveOptions / GenmoveResult

public struct GenmoveOptions {
    public var komi: Double?
    public var level: Int?
    public var playouts: Int?
    public var timeMs: Double?
    public var seed: UInt32?
    public var history: Set<Int32>?
    public var knowledge: Bool?
    public var resign: Bool?

    public init(komi: Double? = nil, level: Int? = nil, playouts: Int? = nil,
                timeMs: Double? = nil, seed: UInt32? = nil, history: Set<Int32>? = nil,
                knowledge: Bool? = nil, resign: Bool? = nil) {
        self.komi = komi
        self.level = level
        self.playouts = playouts
        self.timeMs = timeMs
        self.seed = seed
        self.history = history
        self.knowledge = knowledge
        self.resign = resign
    }
}

public struct GenmoveResult {
    public let ownership: [Float]
    public let playouts: Int
    public let ms: Double
    public let winrate: Double
    public let move: Int
    public let chance: Double?
    public let reason: String?
    public let resign: Bool?
}

// MARK: - urgentReply

/// Après une passe adverse : prendre ou sauver ce qui est en atari,
/// sauf les pierres déjà "réglées" (ownership > 0.9 en valeur absolue).
func urgentReply(_ board: Board, _ ownership: [Float]) -> Int {
    let col = board.turn
    let opp: UInt8 = 3 - col
    var scratch = Board()
    let settled = { (p: Int) -> Bool in abs(ownership[p]) > 0.9 }

    // Capturer les pierres adverses en atari
    for p in POINTS {
        if board.c[p] != opp || settled(p) { continue }
        let libs = countLibs(board, p, 2)
        if libs.count != 1 { continue }
        let lib = libs.point
        if wouldBeLegal(board, lib, col) { return lib }
    }
    // Sauver nos propres pierres en atari
    for p in POINTS {
        if board.c[p] != col || settled(p) { continue }
        let libs = countLibs(board, p, 2)
        if libs.count != 1 { continue }
        let lib = libs.point
        if wouldBeLegal(board, lib, col) && !isSelfAtari(board, lib, col, &scratch) { return lib }
        // Ou capturer les pierres adverses qui mettent notre groupe en atari
        let g = groupOf(board, p)
        for s in g.stones {
            for d in DIRS {
                let q = s + d
                if board.c[q] != opp { continue }
                let near = countLibs(board, q, 2)
                if near.count != 1 { continue }
                let cap = near.point
                if wouldBeLegal(board, cap, col) { return cap }
            }
        }
    }
    return 0
}

// MARK: - safeUrgent

/// Capture évidente qui ne répète pas la position (ko) et qui est sûre
/// (le groupe capturé a au moins 2 pierres, ou la capture donne >= 2 libertés).
func safeUrgent(_ board: Board, _ history: Set<Int32>?) -> Int {
    let col = board.turn
    let opp: UInt8 = 3 - col
    var scratch = Board()
    var seen = Set<Int>()

    func isRepeat(_ p: Int) -> Bool {
        guard let history = history else { return false }
        scratch.copyFrom(board)
        scratch.turn = col
        return !play(&scratch, p) || history.contains(scratch.hash)
    }

    for p in POINTS {
        if board.c[p] != opp { continue }
        let libs = countLibs(board, p, 2)
        if libs.count != 1 { continue }
        let lib = libs.point
        if seen.contains(lib) || !wouldBeLegal(board, lib, col) || isRepeat(lib) { continue }
        seen.insert(lib)
        let captured = groupOf(board, p).stones.count
        scratch.copyFrom(board)
        scratch.turn = col
        if !play(&scratch, lib) { continue }
        if countLibs(scratch, lib, 2).count >= 2 || captured >= 2 { return lib }
    }
    return 0
}

// MARK: - genmove

/// Choisit le coup à jouer à partir des résultats de la recherche MCTS.
/// Applique : urgentReply après une passe, passage si plus rien d'utile,
/// abandon si la partie est perdue, temperature pour les niveaux faibles,
/// et blunder (coup au hasard).
public func genmove(_ board: Board, _ opts: GenmoveOptions) -> GenmoveResult {
    let strength = strengthOf(opts.level ?? STRENGTHS.count - 1)
    let rng = makeRng((opts.seed ?? 7) ^ 0x5bd1e995)

    let searchOpts = SearchOptions(
        komi: opts.komi ?? 0,
        playouts: opts.playouts ?? strength.playouts,
        timeMs: opts.timeMs ?? MOVE_TIME,
        seed: opts.seed ?? 12345,
        history: opts.history,
        knowledge: opts.knowledge ?? true
    )
    let res = search(board, searchOpts)

    let col = board.turn
    let sign: Double = col == BLACK ? 1 : -1
    let root = res.nodes[res.rootIndex]
    let rootChildren = root.children ?? []

    // Enfants avec au moins une visite, triés par nombre de visites décroissant.
    // Tri stable : en cas d'égalité, l'ordre original (index dans children) est préservé,
    // comme le Array.sort stable de JS (ES2019+).
    let kids = rootChildren.enumerated()
        .filter { res.nodes[$0.element].n > 0 }
        .sorted { a, b in
            let na = res.nodes[a.element].n
            let nb = res.nodes[b.element].n
            if na != nb { return na > nb }
            return a.offset < b.offset
        }
        .map { $0.element }

    let passNode = rootChildren.first { res.nodes[$0].move == PASS }
    let moves = kids.filter { res.nodes[$0].move != PASS }

    let winrate: (Int?) -> Double = { idx in
        guard let idx = idx else { return 0 }
        let c = res.nodes[idx]
        return c.n > 0 ? Double(c.w) / Double(c.n) : 0
    }

    let rootWin = root.n > 0 ? 1.0 - Double(root.w) / Double(root.n) : 0.5

    let ownershipDouble = res.ownership.map { Double($0) }

    // Résultat de base partagé par toutes les sorties
    func makeResult(move: Int, chance: Double? = nil, reason: String? = nil, resign: Bool? = nil) -> GenmoveResult {
        return GenmoveResult(
            ownership: res.ownership,
            playouts: res.playouts,
            ms: res.ms,
            winrate: rootWin,
            move: move,
            chance: chance,
            reason: reason,
            resign: resign
        )
    }

    if moves.isEmpty {
        return makeResult(move: PASS)
    }

    var best = moves[0]
    let settled = { (p: Int) -> Bool in abs(res.ownership[p]) > 0.9 }
    let ownScore = estimateScore(board, ownershipDouble, opts.komi ?? 0) * sign

    let empties = POINTS.filter { board.c[$0] == EMPTY }
    let settledCount = empties.filter { abs(res.ownership[$0]) > 0.7 }.count
    let settledRatio = Double(settledCount) / Double(max(1, empties.count))

    // Après une passe adverse : répondre aux urgences ou passer
    if board.last == PASS && board.passes == 1 {
        let urg = urgentReply(board, res.ownership)
        if urg != 0 {
            return makeResult(move: urg)
        }
        let dame = { (p: Int) -> Bool in
            var bl = false, wh = false
            for i in 0..<4 {
                let v = board.c[p + DIRS[i]]
                if v == BLACK { bl = true }
                else if v == WHITE { wh = true }
            }
            return bl && wh
        }
        let contested = POINTS.contains { p in
            board.c[p] == EMPTY && !isEyeish(board, p, col) && !dame(p) && abs(res.ownership[p]) < 0.6
        }
        if !contested || settledRatio > 0.7 {
            return makeResult(move: PASS)
        }
    }

    // Passer si le coup passe est aussi bon que le meilleur coup
    if let passIdx = passNode,
       res.nodes[passIdx].n >= 20,
       board.moves > 16,
       settled(res.nodes[best].move),
       winrate(passIdx) >= winrate(best) - 0.05 {
        return makeResult(move: PASS)
    }

    // Abandon si la recherche et le score estimé donnent la partie perdue
    if opts.resign != false,
       board.moves >= RESIGN_MOVES,
       rootWin < RESIGN_WINRATE,
       ownScore <= -RESIGN_MARGIN {
        return makeResult(move: PASS, resign: true)
    }

    // Aux niveaux avec hasard, une capture évidente reste jouée
    let capture = strength.temp > 0 ? safeUrgent(board, opts.history) : 0
    let urgent = capture != 0 ? moves.first { res.nodes[$0].move == capture } : nil

    func chosen(_ idx: Int) -> GenmoveResult {
        let node = res.nodes[idx]
        let reason = root.kn?.map[node.move]?.reason ?? ""
        return makeResult(move: node.move, chance: winrate(idx), reason: reason)
    }

    if let urgent = urgent, winrate(urgent) >= winrate(best) - 0.05 {
        return chosen(urgent)
    }

    // Temperature : choix pondéré parmi les 8 meilleurs coups
    if strength.temp > 0 {
        let cand = Array(moves.prefix(8))
        let ws = cand.map { pow(Double(res.nodes[$0].n), 1.0 / strength.temp) }
        let tot = ws.reduce(0, +)
        var r = rng() * tot
        for i in 0..<cand.count {
            r -= ws[i]
            if r <= 0 {
                best = cand[i]
                break
            }
        }
    }

    // Blunder : coup légal au hasard
    if rng() < strength.blunder {
        let legal = moves.filter { !isEyeish(board, res.nodes[$0].move, col) }
        if !legal.isEmpty {
            best = legal[Int(rng() * Double(legal.count))]
        }
    }

    return chosen(best)
}
