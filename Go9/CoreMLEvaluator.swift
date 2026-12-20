import CoreML
import Foundation

/// Réseau KataGo converti en Core ML (Go9x9.mlpackage), entrées « V7 ».
/// Règles annoncées au réseau : japonaises (territoire, rien en seki), ko simple, suicide interdit.
nonisolated final class CoreMLEvaluator: PositionEvaluator, @unchecked Sendable {
    enum Failure: Error { case modelMissing, badOutput }
    private let model: MLModel
    private let lock = NSLock()      // un MLModel ne sert qu'un fil à la fois

    convenience init() throws {
        guard let url = Bundle.main.url(forResource: "Go9x9", withExtension: "mlmodelc") else {
            throw Failure.modelMissing
        }
        try self.init(compiledModel: url)
    }

    init(compiledModel url: URL) throws {
        let config = MLModelConfiguration()
        #if targetEnvironment(simulator)
        config.computeUnits = .cpuOnly               // pas de Neural Engine dans le simulateur
        #else
        config.computeUnits = .cpuAndNeuralEngine
        #endif
        model = try MLModel(contentsOf: url, configuration: config)
    }

    private func predict(_ line: [GoBoard]) throws -> MLFeatureProvider {
        let size = line[line.count - 1].size, n = size * size
        let (planes, globals) = Self.encode(line)
        let input = try MLDictionaryFeatureProvider(dictionary: [
            "spatial_input": MLMultiArray(MLShapedArray(scalars: planes, shape: [1, 22, size, size])),
            "global_input": MLMultiArray(MLShapedArray(scalars: globals, shape: [1, 19])),
            "input_mask": MLMultiArray(MLShapedArray(scalars: [Float](repeating: 1, count: n),
                                                     shape: [1, 1, size, size])),
        ])
        return try lock.withLock { try model.prediction(from: input) }
    }

    func evaluate(_ line: [GoBoard]) throws -> Evaluation {
        try evaluation(of: line, from: predict(line))
    }

    /// Avis complet sur une position : territoires, écart de score, et s'il reste des coups utiles.
    func judge(_ line: [GoBoard]) throws -> Judgement {
        let board = line[line.count - 1], size = board.size, n = size * size
        let out = try predict(line)
        guard let owner = out.featureValue(for: "value_ownership_conv")?.multiArrayValue,
              let score = out.featureValue(for: "value_sv3_bias")?.multiArrayValue
        else { throw Failure.badOutput }
        // Sorties vues du joueur au trait, ramenées du côté de Noir
        let sign: Float = board.toPlay == .black ? 1 : -1
        return Judgement(
            ownership: (0..<n).map { sign * tanh(owner[[0, 0, $0 / size, $0 % size] as [NSNumber]].floatValue) },
            lead: sign * 20 * score[[0, 2] as [NSNumber]].floatValue,
            pass: try evaluation(of: line, from: out).policy[n])
    }

    private func evaluation(of line: [GoBoard], from out: MLFeatureProvider) throws -> Evaluation {
        let board = line[line.count - 1], size = board.size, n = size * size
        guard let moves = out.featureValue(for: "policy_p2_conv")?.multiArrayValue,
              let pass = out.featureValue(for: "policy_pass")?.multiArrayValue,
              let value = out.featureValue(for: "value_v3_bias")?.multiArrayValue
        else { throw Failure.badOutput }

        // Politique : softmax sur les coups légaux ; « passer » est en dernière position
        var logits = [Float](repeating: -.infinity, count: n + 1)
        for i in 0..<n where board.cells[i] == .empty {
            var test = board
            if test.play(i) { logits[i] = moves[[0, 0, i / size, i % size] as [NSNumber]].floatValue }
        }
        logits[n] = pass[[0, 0] as [NSNumber]].floatValue

        // Valeur : gain, perte, sans résultat (compté pour moitié)
        let v = Self.softmax((0..<3).map { value[[0, $0] as [NSNumber]].floatValue })
        return Evaluation(policy: Self.softmax(logits), win: v[0] + v[2] / 2)
    }

    static func softmax(_ x: [Float]) -> [Float] {
        let top = x.max() ?? 0
        let e = x.map { exp($0 - top) }
        let sum = e.reduce(0, +)
        return e.map { $0 / sum }
    }

    /// 22 plans de size × size, puis 19 valeurs globales, vus par le joueur au trait.
    /// Simplification : les plans 14 à 17 (shicho) restent à zéro, la recherche compense.
    static func encode(_ line: [GoBoard]) -> (planes: [Float], globals: [Float]) {
        let board = line[line.count - 1], me = board.toPlay, n = board.cells.count
        var planes = [Float](repeating: 0, count: 22 * n)
        var globals = [Float](repeating: 0, count: 19)
        func set(_ plane: Int, _ i: Int) { planes[plane * n + i] = 1 }

        for i in 0..<n {
            set(0, i)                                                   // sur le plateau
            guard board.cells[i] != .empty else { continue }
            set(board.cells[i] == me ? 1 : 2, i)                        // mes pierres, les siennes
            let liberties = board.group(at: i).liberties
            if liberties <= 3 { set(2 + liberties, i) }                 // 1, 2 ou 3 libertés
        }
        if let ko = board.koPoint { set(6, ko) }

        // Les 5 derniers coups
        for (k, past) in line.reversed().prefix(5).enumerated() {
            if let move = past.lastMove { set(9 + k, move) }
            else if past.consecutivePasses > 0 { globals[k] = 1 }
            else { break }                                              // début de partie
        }

        // Le réseau compte l'aire : chaque pierre posée coûte donc un point pour retomber sur le
        // territoire. C'est aussi par là qu'il connaît les prisonniers.
        let komi = Float(board.komi + Double(board.extraBlackStones))
        globals[5] = (me == .white ? komi : -komi) / 20
        globals[9] = 1                                                  // score par territoire
        globals[10] = 1                                                 // pas de territoire en seki
        globals[14] = board.consecutivePasses == 1 ? 1 : 0              // passer finirait la partie
        return (planes, globals)
    }
}
