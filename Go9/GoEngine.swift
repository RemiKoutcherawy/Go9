import Foundation

/// Avis sur une position, du point de vue du joueur au trait.
nonisolated struct Evaluation: Sendable {
    var policy: [Float]   // un poids par intersection, puis le poids de « passer » ; 0 = coup écarté
    var win: Float        // probabilité de gain, de 0 à 1
}

/// Avis d'arbitre, du point de vue de Noir.
nonisolated struct Judgement: Sendable {
    var ownership: [Float]   // à qui revient chaque intersection, de -1 (Blanc) à +1 (Noir)
    var lead: Float          // avance de Noir prévue en fin de partie, komi compris
    var pass: Float          // probabilité que passer soit le meilleur coup
}

/// Source d'avis : le réseau Core ML, ou des parties aléatoires à défaut.
nonisolated protocol PositionEvaluator: Sendable {
    /// `line` : les positions successives, la dernière étant celle à évaluer.
    func evaluate(_ line: [GoBoard]) throws -> Evaluation
    func judge(_ line: [GoBoard]) throws -> Judgement
}

nonisolated extension PositionEvaluator {
    /// Décompte de la position, pierres mortes retirées. Moyenne des avis selon le joueur au trait,
    /// pour ne favoriser personne s'il reste un coup à jouer. Si le réseau échoue : parties aléatoires.
    func finalScore(_ line: [GoBoard]) -> FinalScore {
        var played = line
        while played.count > 1 && played[played.count - 1].consecutivePasses > 0 { played.removeLast() }
        let board = played[played.count - 1]
        var other = board
        other.pass()
        func ownership(_ line: [GoBoard]) -> [Float] {
            ((try? judge(line)) ?? PlayoutEvaluator(samples: 200).judge(line)).ownership
        }
        let a = ownership(played), b = ownership(played + [other])
        return board.finalScore(ownership: zip(a, b).map { ($0 + $1) / 2 })
    }
}

/// Recherche arborescente Monte-Carlo (PUCT).
nonisolated struct GoEngine: Sendable {
    var evaluator: any PositionEvaluator
    var thinkingTime: TimeInterval = 1.0
    var maxVisits = Int.max          // borne la mémoire quand l'évaluation est très rapide

    /// Réseau chargé une seule fois, au premier coup qui en a besoin.
    private static let network = try? CoreMLEvaluator()

    /// Arbitre : il estime le score, compte les points
    /// et dit à l'ordinateur quand la partie est finie.
    static let referee: any PositionEvaluator = network ?? PlayoutEvaluator(samples: 200)
    var referee: any PositionEvaluator = GoEngine.referee

    /// L'ordinateur : le réseau s'il est chargé, sinon des parties aléatoires.
    static let expert = network.map { GoEngine(evaluator: $0) }
        ?? GoEngine(evaluator: PlayoutEvaluator(), thinkingTime: 2, maxVisits: 2000)

    private final class Node {
        let move: Int                // board.cells.count = passer
        let prior: Float
        var visits = 0
        var wins: Float = 0          // du point de vue de celui qui a joué `move`
        var final: Float?            // résultat, si la partie finit ici
        var children: [Node] = []
        init(move: Int, prior: Float) { self.move = move; self.prior = prior }
    }

    /// Indice de l'intersection à jouer, ou nil pour passer.
    func chooseMove(line: [GoBoard]) -> Int? {
        guard let board = line.last else { return nil }
        let recent = Array(line.suffix(6))
        // Plus rien d'utile à jouer : en règle japonaise, remplir son territoire coûterait des points
        if !isEarly(board), let opinion = try? referee.judge(recent), opinion.pass > 0.5 { return nil }
        let root = Node(move: -1, prior: 1)
        let deadline = Date().addingTimeInterval(thinkingTime)
        while root.visits < 2 || (root.visits < maxVisits && Date() < deadline) {
            visit(root, from: recent)
            if root.visits == 1 { root.children = playable(root.children, on: board) }
        }
        guard let best = root.children.max(by: { $0.visits < $1.visits }) else { return nil }
        return best.move == board.cells.count ? nil : best.move
    }

    /// Même perdu d'avance, l'ordinateur ne passe pas le premier tant que le plateau est peu rempli.
    private func playable(_ children: [Node], on board: GoBoard) -> [Node] {
        guard board.consecutivePasses == 0, isEarly(board) else { return children }
        let moves = children.filter { $0.move != board.cells.count }
        return moves.isEmpty ? children : moves
    }

    private func isEarly(_ board: GoBoard) -> Bool {
        board.cells.filter { $0 != .empty }.count * 5 < board.cells.count * 2
    }

    private func visit(_ root: Node, from start: [GoBoard]) {
        var line = start, node = root, path = [root]
        // 1. Descendre vers la feuille la plus prometteuse
        while !node.children.isEmpty {
            node = select(node)
            path.append(node)
            var next = line[line.count - 1]
            if node.move == next.cells.count { next.pass() } else { next.play(node.move) }
            line.append(next)
        }
        // 2. Évaluer la feuille, et la développer
        let board = line[line.count - 1]
        var win: Float
        if board.isGameOver {
            if node.final == nil {
                let s = referee.finalScore(line)
                node.final = (s.black > s.white) == (board.toPlay == .black) ? 1 : 0
            }
            win = node.final!
        } else {
            let e = (try? evaluator.evaluate(line)) ?? PlayoutEvaluator().evaluate(line)
            win = e.win
            let sum = max(e.policy.reduce(0, +), .leastNormalMagnitude)
            node.children = e.policy.indices.filter { e.policy[$0] > 0 }
                .map { Node(move: $0, prior: e.policy[$0] / sum) }
        }
        // 3. Remonter le résultat en changeant de point de vue à chaque coup
        for n in path.reversed() {
            win = 1 - win
            n.visits += 1
            n.wins += win
        }
    }

    private func select(_ parent: Node) -> Node {
        let explore = 1.1 * Float(parent.visits).squareRoot()
        let unvisited = max(0, 1 - parent.wins / Float(parent.visits) - 0.1)
        func score(_ c: Node) -> Float {
            let q = c.visits == 0 ? unvisited : c.wins / Float(c.visits)
            return q + explore * c.prior / Float(1 + c.visits)
        }
        var best = parent.children[0], bestScore = score(best)
        for c in parent.children.dropFirst() {
            let s = score(c)
            if s > bestScore { best = c; bestScore = s }
        }
        return best
    }
}

/// Solution de repli sans réseau : une partie aléatoire par évaluation.
nonisolated struct PlayoutEvaluator: PositionEvaluator {
    var samples = 64                 // parties jouées pour un avis d'arbitre

    func judge(_ line: [GoBoard]) -> Judgement {
        let board = line[line.count - 1]
        var ownership = [Float](repeating: 0, count: board.cells.count), lead: Float = 0
        var rng = XorShift(seed: .random(in: 1...UInt64.max))
        for _ in 0..<samples {
            let owners = board.playoutOwners(using: &rng)
            for (i, s) in owners.enumerated() where s != .empty { ownership[i] += s == .black ? 1 : -1 }
            lead += Float(board.lead(owners: owners))
        }
        return Judgement(ownership: ownership.map { $0 / Float(samples) }, lead: lead / Float(samples), pass: 0)
    }

    func evaluate(_ line: [GoBoard]) -> Evaluation {
        let board = line[line.count - 1], me = board.toPlay, n = board.cells.count
        var policy = [Float](repeating: 0, count: n + 1)
        var found = false
        for i in 0..<n where board.cells[i] == .empty && !board.isEye(i, for: me) {
            var test = board
            if test.play(i) { policy[i] = 1; found = true }
        }
        if !found || board.consecutivePasses == 1 { policy[n] = 1 }
        var rng = XorShift(seed: .random(in: 1...UInt64.max))
        return Evaluation(policy: policy, win: (board.lead(owners: board.playoutOwners(using: &rng)) > 0) == (me == .black) ? 1 : 0)
    }
}
