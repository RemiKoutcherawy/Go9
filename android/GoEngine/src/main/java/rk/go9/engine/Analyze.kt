package rk.go9.engine
import kotlin.math.abs
import kotlin.math.min
data class Chain(val color: Int, val stones: List<Int>, val libs: List<Int>, val id: Int, var tac: TacticalResult)
data class Region(val pts: List<Int>, val all: List<Int>, val touch: Int, val border: List<Int>)
data class Army(
    val color: Int,
    val chains: MutableList<Chain>,
    val stones: MutableList<Int>,
    val libs: MutableSet<Int>,
    val regions: MutableList<Region>,
    var eyes: Double,
    var pot: Double,
    var space: Int,
    var code: Int
)
data class Analysis(
    val chains: List<Chain>,
    val cid: IntArray,
    val armies: List<Army>,
    val aid: IntArray,
    val inf: FloatArray,
    val regions: List<Region>
)
data class Suggestion(val reason: String, val value: Double, val weight: Int)
data class SuggestResult(val map: MutableMap<Int, Suggestion>, val pen: MutableMap<Int, String>, val analysis: Analysis)
private fun distance(p: Int, q: Int) = abs(px(p) - px(q)) + abs(py(p) - py(q))
private fun findChains(b: Board, cid: IntArray): List<Chain> {
    val chains = mutableListOf<Chain>()
    for (p in POINTS) {
        if (!isStone(b.c[p]) || cid[p] >= 0) continue
        val g = groupOf(b, p)
        for (s in g.stones) cid[s] = chains.size
        chains.add(Chain(g.color, g.stones, g.libs, chains.size, TacticalResult("safe", 0, 0)))
    }
    for (g in chains) if (g.libs.size <= 3) g.tac = tactical(b, g.stones[0])
    return chains
}
private class UnionFind(n: Int) {
    private val parent = IntArray(n) { it }
    fun find(i: Int): Int {
        if (parent[i] != i) parent[i] = find(parent[i])
        return parent[i]
    }
    fun union(i: Int, j: Int) {
        parent[find(i)] = find(j)
    }
}
// Deux chaînes de même couleur qui partagent au moins deux libertés sont liées.
private fun linkBySharedLiberties(chains: List<Chain>, cid: IntArray, links: UnionFind) {
    for (g in chains) {
        val shared = g.libs.flatMap { l -> DIRS.map { d -> cid[l + d] }.distinct() }.groupingBy { it }.eachCount()
        for ((j, n) in shared) if (n >= 2 && j > g.id && chains[j].color == g.color) links.union(g.id, j)
    }
}
// Diagonale dont l'adversaire n'occupe aucun des deux points de coupe.
private fun linkDiagonals(c: IntArray, cid: IntArray, p: Int, links: UnionFind) {
    val v = c[p]
    for (i in 0 until 4) {
        val q = p + DIAG[i]
        if (c[q] == v && cid[q] != cid[p] && c[p + CROSS[i][0]] != 3 - v && c[p + CROSS[i][1]] != 3 - v) links.union(cid[p], cid[q])
    }
}
// Saut d'un point que l'adversaire n'encadre pas des deux côtés.
private fun linkJumps(c: IntArray, cid: IntArray, p: Int, links: UnionFind) {
    val v = c[p]
    for (d in DIRS) {
        val m = p + d
        val q = p + 2 * d
        if (q < 0 || q >= SIZE || c[m] != EMPTY || c[q] != v || cid[q] == cid[p]) continue
        val side = if (abs(d) == 1) W else 1
        if (c[m + side] != 3 - v || c[m - side] != 3 - v) links.union(cid[p], cid[q])
    }
}
private fun analysisRegion(c: IntArray, cid: IntArray, deadMark: BooleanArray, seen: BooleanArray, p: Int): Region {
    val pts = mutableListOf<Int>()
    val st = mutableListOf(p)
    val border = linkedSetOf<Int>()
    var touch = 0
    seen[p] = true
    while (st.isNotEmpty()) {
        val q = st.removeAt(st.lastIndex)
        pts.add(q)
        for (d in DIRS) {
            val r = q + d
            val v = c[r]
            if (v == EDGE || seen[r]) continue
            if (v == EMPTY || deadMark[r]) {
                seen[r] = true
                st.add(r)
            } else {
                touch = touch or v
                border.add(cid[r])
            }
        }
    }
    return Region(pts.filter { c[it] == EMPTY }, pts, touch, border.toList())
}
private fun findRegions(c: IntArray, cid: IntArray, deadMark: BooleanArray): List<Region> {
    val regions = mutableListOf<Region>()
    val seen = BooleanArray(SIZE)
    for (p in POINTS) {
        if ((c[p] == EMPTY || deadMark[p]) && !seen[p]) regions.add(analysisRegion(c, cid, deadMark, seen, p))
    }
    return regions
}
// Petite région bordée par une seule couleur : un œil possible.
private fun isEyeSpace(r: Region) = isStone(r.touch) && r.all.size <= 12
private fun influence(c: IntArray, deadMark: BooleanArray): FloatArray {
    val inf = FloatArray(SIZE)
    val w = floatArrayOf(4f, 3f, 2f, 1f)
    for (p in POINTS) {
        if (!isStone(c[p]) || deadMark[p]) continue
        val s = colorSign(c[p])
        for (q in POINTS) {
            val d = distance(p, q)
            if (d <= 3) inf[q] += s * w[d]
        }
    }
    return inf
}
private fun gatherArmies(chains: List<Chain>, links: UnionFind, aid: IntArray): List<Army> {
    val armies = mutableListOf<Army>()
    val aidOf = hashMapOf<Int, Int>()
    for (g in chains) {
        val ai = aidOf.getOrPut(links.find(g.id)) {
            armies.add(Army(g.color, mutableListOf(), mutableListOf(), linkedSetOf(), mutableListOf(), 0.0, 0.0, 0, 3))
            armies.lastIndex
        }
        val a = armies[ai]
        a.chains.add(g)
        a.stones.addAll(g.stones)
        a.libs.addAll(g.libs)
        for (s in g.stones) aid[s] = ai
    }
    return armies
}
private fun eyeValue(b: Board, r: Region): Double {
    val n = r.pts.size
    val inR = r.all.toSet()
    return when {
        n == 0 -> if (r.all.size >= 3) 1.0 else 0.5
        n == 1 -> if (r.all.size == 1 && !isEyeish(b, r.pts[0], r.touch)) 0.0 else 1.0
        n <= 3 -> 1.0
        n == 4 && r.all.all { q -> DIRS.count { d -> inR.contains(q + d) } == 2 } -> 1.0
        n <= 5 -> 1.5
        else -> 2.0
    }
}
// Points vides à deux pas au plus de l'armée, hors de ses régions : ceux qu'elle influence et ceux où elle peut s'étendre.
private fun measureSpace(c: IntArray, inf: FloatArray, a: Army) {
    val s = colorSign(a.color)
    val inRegion = a.regions.flatMap { it.all }.toSet()
    val near = POINTS.filter { q -> c[q] == EMPTY && !inRegion.contains(q) && a.stones.any { p -> distance(p, q) <= 2 } }
    a.eyes = min(3.0, a.eyes)
    a.pot = min(1.5, near.count { inf[it] * s >= 3f } / 6.0)
    a.space = near.count { inf[it] * s >= -1f }
}
// De 6 (vie inconditionnelle) à 1 (morte).
private fun armyCode(a: Army, benson: Set<Int>): Int {
    val unsettled = a.chains.any { it.tac.status != "safe" }
    val shape = a.eyes + a.pot
    return when {
        benson.containsAll(a.stones) -> 6
        a.chains.all { it.tac.status == "dead" } -> 1
        a.eyes >= 2 && !unsettled -> 5
        shape >= 2 -> 4
        shape >= 1 || a.space >= 8 || a.libs.size >= 5 -> 3
        unsettled || shape >= 0.5 || a.space >= 4 -> 2
        else -> 1
    }
}
fun analyze(b: Board): Analysis {
    val c = b.c
    val cid = IntArray(SIZE) { -1 }
    val chains = findChains(b, cid)
    val links = UnionFind(chains.size)
    linkBySharedLiberties(chains, cid, links)
    for (p in POINTS) {
        if (!isStone(c[p])) continue
        linkDiagonals(c, cid, p, links)
        linkJumps(c, cid, p, links)
    }
    val deadMark = BooleanArray(SIZE)
    for (g in chains) if (g.tac.status == "dead") for (s in g.stones) deadMark[s] = true
    val regions = findRegions(c, cid, deadMark)
    val eyeSpaces = regions.filter(::isEyeSpace)
    for (r in eyeSpaces) for (j in r.border) links.union(r.border[0], j)
    val inf = influence(c, deadMark)
    val aid = IntArray(SIZE) { -1 }
    val armies = gatherArmies(chains, links, aid)
    for (r in eyeSpaces) {
        val a = armies[aid[chains[r.border[0]].stones[0]]]
        a.regions.add(r)
        a.eyes += eyeValue(b, r)
    }
    val benson = bensonAlive(b, BLACK) + bensonAlive(b, WHITE)
    for (a in armies) {
        measureSpace(c, inf, a)
        a.code = armyCode(a, benson)
    }
    return Analysis(chains, cid, armies, aid, inf, regions)
}
private class SuggestionBook(private val b: Board) {
    val map = linkedMapOf<Int, Suggestion>()
    val pen = linkedMapOf<Int, String>()
    fun add(p: Int, reason: String, value: Double, weight: Int) {
        if (p <= 0 || b.c[p] != EMPTY || !wouldBeLegal(b, p, b.turn)) return
        val o = map[p]
        if (o == null || value > o.value) map[p] = Suggestion(reason, value, weight)
    }
}
private fun suggestTactical(b: Board, a: Analysis, book: SuggestionBook) {
    for (g in a.chains) {
        val t = g.tac
        val big = min(0.12, g.stones.size * 0.03)
        val dead = t.status == "dead"
        when {
            t.status == "safe" -> continue
            g.color != b.turn -> book.add(t.attack, if (g.libs.size == 1) "capture" else "ladder", (if (dead) 0.68 else 0.84) + big, 40)
            dead -> for (l in g.libs) book.pen[l] = "lost"
            else -> book.add(t.defend, "save", 0.84 + big, 40)
        }
    }
}
private fun adjacentArmies(b: Board, aid: IntArray, p: Int, color: Int) = DIRS.filter { b.c[p + it] == color }.map { aid[p + it] }.toSet()
private fun suggestLinks(b: Board, a: Analysis, book: SuggestionBook) {
    val col = b.turn
    val scratch = Board()
    for (p in POINTS) {
        if (b.c[p] != EMPTY) continue
        val mine = adjacentArmies(b, a.aid, p, col)
        val theirs = adjacentArmies(b, a.aid, p, 3 - col)
        if (mine.size >= 2 && mine.any { a.armies[it].code <= 3 }) book.add(p, "connect", 0.62, 10)
        if (theirs.size >= 2 && theirs.any { a.armies[it].code <= 4 } && !isSelfAtari(b, p, col, scratch)) book.add(p, "cut", 0.6, 10)
    }
}
// Point de la région qui touche le plus d'autres points de la région, le premier à égalité.
private fun vitalPoint(r: Region): Int {
    val inR = r.all.toSet()
    return r.pts.maxBy { q -> DIRS.count { d -> inR.contains(q + d) } }
}
private fun suggestEyes(b: Board, army: Army, book: SuggestionBook) {
    val own = army.color == b.turn
    for (r in army.regions) if (r.pts.size in 3..6) book.add(vitalPoint(r), if (own) "eye" else "kill", 0.7, 15)
    if (!own || army.code > 3 || army.libs.size > 3) return
    for (l in army.libs) if (countEmpty(b, l) >= 3) book.add(l, "run", 0.58, 8)
}
private val APPROACHES = listOf(2 to 4, 6 to 4, 4 to 2, 4 to 6, 2 to 2, 6 to 6, 2 to 6, 6 to 2)
fun suggest(b: Board): SuggestResult {
    val a = analyze(b)
    val book = SuggestionBook(b)
    suggestTactical(b, a, book)
    suggestLinks(b, a, book)
    for (army in a.armies) if (army.code in 2..4) suggestEyes(b, army, book)
    if (b.moves <= 1) book.add(pt(4, 4), "center", 0.7, 20)
    if (b.moves <= 3) for ((x, y) in APPROACHES) book.add(pt(x, y), "approach", 0.58, 8)
    for (p in book.map.keys) book.pen.remove(p)
    return SuggestResult(book.map, book.pen, a)
}
