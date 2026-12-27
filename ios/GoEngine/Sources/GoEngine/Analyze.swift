// Analyse statique : chaînes, armées, régions, yeux, influence.
// Puis suggest() : coups motivés par l'analyse (captures, échelles, connexions, coupes, yeux).
// Port fidèle de engine.js — structures de données et ordre d'itération identiques.

import Foundation

// MARK: - Structures de données

/// Une chaîne (groupe de pierres) avec son statut tactique.
public struct Chain {
    public let color: UInt8
    public let stones: [Int]
    public let libs: [Int]
    public let id: Int
    public var tac: TacticalResult
}

/// Une région de points vides (et pierres mortes) bordée par des chaînes.
public struct Region {
    /// Points vides de la région
    public let pts: [Int]
    /// Tous les points de la région (vides + pierres mortes)
    public let all: [Int]
    /// Couleurs bordant la région (bitmask : 1=noir, 2=blanc, 3=les deux)
    public let touch: UInt8
    /// Identifiants des chaînes bordant la région
    public let border: [Int]
}

/// Une armée : ensemble de chaînes connectées (union-find).
public struct Army {
    public let color: UInt8
    public var chains: [Chain]
    public var stones: [Int]
    public var libs: Set<Int>
    public var regions: [Region]
    public var eyes: Double
    public var pot: Double
    public var space: Int
    /// Code de vie : 1=mort, 2=précaire, 3=incertain, 4=vivant, 5=2 yeux, 6=Benson
    public var code: Int
}

/// Résultat complet de l'analyse statique.
public struct Analysis {
    public let chains: [Chain]
    public let cid: [Int16]
    public let armies: [Army]
    public let aid: [Int16]
    public let inf: [Float]
    public let regions: [Region]
}

/// Une suggestion de coup avec sa motivation.
public struct Suggestion {
    public let reason: String
    public let value: Double
    public let weight: Int
}

/// Résultat de suggest() : coups motivés + pénalités + analyse.
public struct SuggestResult {
    public let map: [Int: Suggestion]
    public let pen: [Int: String]
    public let analysis: Analysis
}

// MARK: - analyze

/// Analyse statique complète du plateau.
public func analyze(_ b: Board) -> Analysis {
    let c = b.c
    var chains: [Chain] = []
    var cid = [Int16](repeating: -1, count: cellCount)

    // 1. Identifier les chaînes (groupes de pierres)
    for p in boardPoints {
        let v = c[p]
        if (v != blackStone && v != whiteStone) || cid[p] >= 0 { continue }
        let g = groupOf(b, p)
        let id = chains.count
        for s in g.stones { cid[s] = Int16(id) }
        chains.append(Chain(
            color: g.color,
            stones: g.stones,
            libs: g.libs,
            id: id,
            tac: TacticalResult(status: "", attack: 0, defend: 0)
        ))
    }

    // 2. Statut tactique de chaque chaîne
    for i in chains.indices {
        let g = chains[i]
        chains[i].tac = g.libs.count <= 3
            ? tactical(b, g.stones[0])
            : TacticalResult(status: "safe", attack: 0, defend: 0)
    }

    // 3. Union-find pour regrouper les chaînes connectées
    var parent = Array(chains.indices)

    func find(_ i: Int) -> Int {
        if parent[i] != i {
            parent[i] = find(parent[i])
        }
        return parent[i]
    }

    func union(_ i: Int, _ j: Int) {
        parent[find(i)] = find(j)
    }

    // 3a. Chaînes partageant au moins 2 libertés communes
    var shared: [Int: Set<Int>] = [:]
    for g in chains {
        for l in g.libs {
            for d in orthogonalSteps {
                let j = Int(cid[l + d])
                if j > g.id && chains[j].color == g.color {
                    let k = g.id * 1000 + j
                    if shared[k] == nil { shared[k] = Set<Int>() }
                    shared[k]!.insert(l)
                }
            }
        }
    }
    for (k, s) in shared {
        if s.count >= 2 {
            union(k / 1000, k % 1000)
        }
    }

    // 3b. Connexions diagonales et sauts de deux points
    for p in boardPoints {
        let v = c[p]
        if v != blackStone && v != whiteStone { continue }
        // Diagonales
        for i in 0..<4 {
            let q = p + diagonalSteps[i]
            if c[q] == v && cid[q] != cid[p]
                && c[p + crossSteps[i].0] != 3 - v && c[p + crossSteps[i].1] != 3 - v {
                union(Int(cid[p]), Int(cid[q]))
            }
        }
        // Sauts de deux points (connexion en "cavalier" le long d'une ligne)
        for d in orthogonalSteps {
            let m = p + d
            let q = p + 2 * d
            if q < 0 || q >= cellCount || c[m] != emptyCell || c[q] != v || cid[q] == cid[p] { continue }
            let side = (d == 1 || d == -1) ? rowStride : 1
            if c[m + side] != 3 - v || c[m - side] != 3 - v {
                union(Int(cid[p]), Int(cid[q]))
            }
        }
    }

    // 4. Marquer les pierres mortes
    var deadMark = [UInt8](repeating: 0, count: cellCount)
    for g in chains {
        if g.tac.status == "dead" {
            for s in g.stones { deadMark[s] = 1 }
        }
    }

    // 5. Identifier les régions (points vides + pierres mortes connectées)
    var regions: [Region] = []
    var rid = [Int16](repeating: -1, count: cellCount)
    for p in boardPoints {
        if (c[p] != emptyCell && deadMark[p] == 0) || rid[p] >= 0 { continue }
        var pts: [Int] = []
        var st = [p]
        var border = Set<Int>()
        let id = regions.count
        var touch: UInt8 = 0
        rid[p] = Int16(id)
        while !st.isEmpty {
            let q = st.removeLast()
            pts.append(q)
            for d in orthogonalSteps {
                let r = q + d
                let v = c[r]
                if v == edgeCell || rid[r] >= 0 { continue }
                if v == emptyCell || deadMark[r] != 0 {
                    rid[r] = Int16(id)
                    st.append(r)
                } else {
                    touch |= v
                    border.insert(Int(cid[r]))
                }
            }
        }
        let empties = pts.filter { c[$0] == emptyCell }
        regions.append(Region(pts: empties, all: pts, touch: touch, border: Array(border)))
    }

    // 6. Unir les chaînes bordant une petite région monochrome
    for r in regions {
        if (r.touch == blackStone || r.touch == whiteStone) && r.all.count <= 12 && r.border.count > 1 {
            for j in r.border {
                union(r.border[0], j)
            }
        }
    }

    // 7. Calculer l'influence (distance de Manhattan <= 3)
    var inf = [Float](repeating: 0, count: cellCount)
    let w: [Float] = [4, 3, 2, 1]
    for p in boardPoints {
        let v = c[p]
        if (v != blackStone && v != whiteStone) || deadMark[p] != 0 { continue }
        let s: Float = v == blackStone ? 1 : -1
        for q in boardPoints {
            let d = abs(px(p) - px(q)) + abs(py(p) - py(q))
            if d <= 3 {
                inf[q] += s * w[d]
            }
        }
    }

    // 8. Construire les armées à partir de l'union-find
    var armies: [Army] = []
    var aidOf: [Int: Int] = [:]
    var aid = [Int16](repeating: -1, count: cellCount)
    let benson: [Set<Int>?] = [nil, bensonAlive(b, blackStone), bensonAlive(b, whiteStone)]

    for g in chains {
        let r = find(g.id)
        if aidOf[r] == nil {
            aidOf[r] = armies.count
            armies.append(Army(
                color: g.color,
                chains: [],
                stones: [],
                libs: Set(),
                regions: [],
                eyes: 0,
                pot: 0,
                space: 0,
                code: 3
            ))
        }
        let ai = aidOf[r]!
        armies[ai].chains.append(g)
        armies[ai].stones.append(contentsOf: g.stones)
        for l in g.libs { armies[ai].libs.insert(l) }
        for s in g.stones { aid[s] = Int16(ai) }
    }

    // 9. Valeur des yeux et affectation des régions aux armées
    func eyeValue(_ r: Region, _ col: UInt8) -> Double {
        let n = r.pts.count
        let inR = Set(r.all)
        if n == 0 { return r.all.count >= 3 ? 1 : 0.5 }
        if n == 1 { return r.all.count == 1 && !isEyeish(b, r.pts[0], col) ? 0 : 1 }
        if n <= 3 { return 1 }
        if n == 4 && r.all.allSatisfy({ q in orthogonalSteps.filter({ d in inR.contains(q + d) }).count == 2 }) { return 1 }
        if n <= 5 { return 1.5 }
        return 2
    }

    for r in regions {
        if (r.touch != blackStone && r.touch != whiteStone) || r.all.count > 12 || r.border.isEmpty { continue }
        let root = find(r.border[0])
        guard let ai = aidOf[root] else { continue }
        armies[ai].regions.append(r)
        armies[ai].eyes += eyeValue(r, r.touch)
    }

    // 10. Statistiques finales et code de vie de chaque armée
    for ai in armies.indices {
        let a = armies[ai]
        let s: Float = a.color == blackStone ? 1 : -1

        var inRegion = Set<Int>()
        for r in a.regions {
            for q in r.all { inRegion.insert(q) }
        }

        var near = Set<Int>()
        for p in a.stones {
            for q in boardPoints {
                if c[q] == emptyCell && !inRegion.contains(q)
                    && abs(px(p) - px(q)) + abs(py(p) - py(q)) <= 2 {
                    near.insert(q)
                }
            }
        }

        var terr = 0
        var space = 0
        for q in near {
            if inf[q] * s >= 3 { terr += 1 }
            if inf[q] * s >= -1 { space += 1 }
        }

        armies[ai].eyes = min(3, armies[ai].eyes)
        armies[ai].pot = min(1.5, Double(terr) / 6.0)
        armies[ai].space = space

        let allDead = armies[ai].chains.allSatisfy { $0.tac.status == "dead" }
        let unsettled = armies[ai].chains.contains { $0.tac.status != "safe" }
        let bensonSet = benson[Int(armies[ai].color)]!

        if armies[ai].stones.allSatisfy({ q in bensonSet.contains(q) }) {
            armies[ai].code = 6
        } else if allDead {
            armies[ai].code = 1
        } else if armies[ai].eyes >= 2 && !unsettled {
            armies[ai].code = 5
        } else if armies[ai].eyes + armies[ai].pot >= 2 {
            armies[ai].code = 4
        } else if armies[ai].eyes + armies[ai].pot >= 1 || armies[ai].space >= 8 || armies[ai].libs.count >= 5 {
            armies[ai].code = 3
        } else if unsettled || armies[ai].eyes + armies[ai].pot >= 0.5 || armies[ai].space >= 4 {
            armies[ai].code = 2
        } else {
            armies[ai].code = 1
        }
    }

    return Analysis(chains: chains, cid: cid, armies: armies, aid: aid, inf: inf, regions: regions)
}

// MARK: - suggest

/// Suggère des coups motivés par l'analyse statique.
/// Retourne une map point -> suggestion, une map de pénalités, et l'analyse.
public func suggest(_ b: Board) -> SuggestResult {
    let analysis = analyze(b)
    let col = b.turn
    let opp: UInt8 = 3 - col
    var map: [Int: Suggestion] = [:]
    var pen: [Int: String] = [:]
    var scratch = Board()

    func add(_ p: Int, _ reason: String, _ value: Double, _ weight: Int) {
        if p <= 0 || b.c[p] != emptyCell || !wouldBeLegal(b, p, col) { return }
        if let o = map[p] {
            if value > o.value {
                map[p] = Suggestion(reason: reason, value: value, weight: weight)
            }
        } else {
            map[p] = Suggestion(reason: reason, value: value, weight: weight)
        }
    }

    // Coups tactiques : captures, échelles, saves
    for g in analysis.chains {
        let t = g.tac
        let big = min(0.12, Double(g.stones.count) * 0.03)
        if t.status == "safe" { continue }
        if g.color == opp && t.attack != 0 {
            add(t.attack, g.libs.count == 1 ? "capture" : "ladder",
                (t.status == "dead" ? 0.68 : 0.84) + big, 40)
        }
        if g.color == col && t.status == "unsettled" && t.defend != 0 {
            add(t.defend, "save", 0.84 + big, 40)
        }
        if g.color == col && t.status == "dead" {
            for l in g.libs { pen[l] = "lost" }
        }
    }

    // Connexions et coupes
    for p in boardPoints {
        if b.c[p] != emptyCell { continue }
        var mine = Set<Int>()
        var theirs = Set<Int>()
        for d in orthogonalSteps {
            let v = b.c[p + d]
            if v == col { mine.insert(Int(analysis.aid[p + d])) }
            else if v == opp { theirs.insert(Int(analysis.aid[p + d])) }
        }
        if mine.count >= 2 && mine.contains(where: { analysis.armies[$0].code <= 3 }) {
            add(p, "connect", 0.62, 10)
        }
        if theirs.count >= 2 && theirs.contains(where: { analysis.armies[$0].code <= 4 })
            && !isSelfAtari(b, p, col, &scratch) {
            add(p, "cut", 0.6, 10)
        }
    }

    // Yeux vitaux et fuites
    for a in analysis.armies {
        if a.code < 2 || a.code > 4 { continue }
        for r in a.regions {
            if r.pts.count < 3 || r.pts.count > 6 { continue }
            let inR = Set(r.all)
            var vital = 0
            var best = -1
            for q in r.pts {
                let k = orthogonalSteps.filter({ d in inR.contains(q + d) }).count
                if k > best { best = k; vital = q }
            }
            add(vital, a.color == col ? "eye" : "kill", 0.7, 15)
        }
        if a.color == col && a.code <= 3 && a.libs.count <= 3 {
            for l in a.libs {
                if orthogonalSteps.filter({ d in b.c[l + d] == emptyCell }).count >= 3 {
                    add(l, "run", 0.58, 8)
                }
            }
        }
    }

    // Coups d'ouverture
    if b.moves <= 1 { add(pt(4, 4), "center", 0.7, 20) }
    if b.moves <= 3 {
        for (x, y) in [(2, 4), (6, 4), (4, 2), (4, 6), (2, 2), (6, 6), (2, 6), (6, 2)] {
            add(pt(x, y), "approach", 0.58, 8)
        }
    }

    // Retirer les pénalités des points qui ont une suggestion
    for p in map.keys { pen.removeValue(forKey: p) }

    return SuggestResult(map: map, pen: pen, analysis: analysis)
}
