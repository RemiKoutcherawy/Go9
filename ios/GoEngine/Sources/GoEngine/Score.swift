// Score japonais : territoryScore, estimateScore.
// Port fidèle de engine.js.

// MARK: - TerritoryResult

public struct TerritoryResult {
    /// Points de territoire par couleur (1 = noir, 2 = blanc)
    public let territory: [UInt8: [Int]]
    /// Prisonniers : [0, capsNoir, capsBlanc] (index 0 inutilisé, comme en JS)
    public let prisoners: [Int]
    /// Score noir : territoire + prisonniers
    public let black: Int
    /// Score blanc : territoire + prisonniers + komi
    public let white: Double
    /// Marge : black - white
    public let margin: Double
    /// Points de seki
    public let seki: [Int]
}

// MARK: - OWNED

/// Seuil au-delà duquel un point d'une région ouverte est compté à celui
/// que les simulations lui donnent.
public let OWNED = 0.3

// MARK: - territoryScore

/// Décompte japonais du score.
/// - Les pierres mortes sont retirées et comptées comme prisonniers.
/// - Les régions bordées par une seule couleur lui reviennent entièrement.
/// - Les régions ouvertes (bordées par les deux couleurs) sont réparties
///   selon l'ownership si fourni, sinon ignorées.
/// - Les régions en seki sont neutres.
public func territoryScore(_ board: Board, _ dead: Set<Int>, _ komi: Double, _ ownership: [Double]? = nil) -> TerritoryResult {
    var c = board.c
    var terr: [UInt8: [Int]] = [1: [], 2: []]
    var prisoners = [0, board.caps[1], board.caps[2]]

    // Retirer les pierres mortes, les compter comme prisonniers de l'adversaire
    for p in dead {
        prisoners[Int(3 - c[p])] += 1
        c[p] = EMPTY
    }

    let seki = sekiStones(c)
    var seen = [UInt8](repeating: 0, count: SIZE)
    var region: [Int] = []

    for p in POINTS {
        if c[p] != EMPTY || seen[p] != 0 { continue }
        region.removeAll()
        var touch: UInt8 = 0
        var inSeki = false
        var st = [p]
        seen[p] = 1
        while !st.isEmpty {
            let q = st.removeLast()
            region.append(q)
            for d in DIRS {
                let r = q + d
                let v = c[r]
                if v == EMPTY && seen[r] == 0 {
                    seen[r] = 1
                    st.append(r)
                } else if v == BLACK || v == WHITE {
                    touch |= v
                    if seki.contains(r) { inSeki = true }
                }
            }
        }
        if inSeki { continue }
        if touch == BLACK || touch == WHITE {
            terr[touch]!.append(contentsOf: region)
        } else if let ownership = ownership {
            for q in region {
                if ownership[q] >= OWNED { terr[BLACK]!.append(q) }
                else if ownership[q] <= -OWNED { terr[WHITE]!.append(q) }
            }
        }
    }

    let blackTerritory = terr[1]!.count
    let whiteTerritory = terr[2]!.count
    let black = blackTerritory + prisoners[1]
    let white = Double(whiteTerritory + prisoners[2]) + komi
    let margin = Double(blackTerritory + prisoners[1]) - Double(whiteTerritory + prisoners[2]) - komi

    return TerritoryResult(
        territory: terr,
        prisoners: prisoners,
        black: black,
        white: white,
        margin: margin,
        seki: Array(seki)
    )
}

// MARK: - estimateScore

/// Estimation rapide du score à partir de l'ownership.
public func estimateScore(_ board: Board, _ ownership: [Double], _ komi: Double) -> Double {
    return territoryScore(board, deadStones(board, ownership), komi, ownership).margin
}
