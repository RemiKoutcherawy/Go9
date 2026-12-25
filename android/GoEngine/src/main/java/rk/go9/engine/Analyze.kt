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
fun analyze(b: Board): Analysis {
    val chains = mutableListOf<Chain>()
    val cid = IntArray(SIZE) { -1 }
    val c = b.c
    for (p in POINTS) {
        val v = c[p]
        if ((v != BLACK && v != WHITE) || cid[p] >= 0) continue
        val g = groupOf(b, p)
        val id = chains.size
        for (s in g.stones) cid[s] = id
        chains.add(Chain(g.color, g.stones, g.libs, id, TacticalResult("", 0, 0)))
    }
    for (i in chains.indices) {
        val g = chains[i]
        chains[i].tac = if (g.libs.size <= 3) tactical(b, g.stones[0]) else TacticalResult("safe", 0, 0)
    }
    val parent = IntArray(chains.size) { it }
    fun find(i: Int): Int {
        if (parent[i] != i) parent[i] = find(parent[i])
        return parent[i]
    }
    fun union(i: Int, j: Int) {
        parent[find(i)] = find(j)
    }
    val shared = linkedMapOf<Int, MutableSet<Int>>()
    for (g in chains) {
        for (l in g.libs) {
            for (d in DIRS) {
                val j = cid[l + d]
                if (j > g.id && chains[j].color == g.color) {
                    val k = g.id * 1000 + j
                    if (!shared.containsKey(k)) shared[k] = linkedSetOf()
                    shared[k]!!.add(l)
                }
            }
        }
    }
    for ((k, s) in shared) if (s.size >= 2) union(k / 1000, k % 1000)
    for (p in POINTS) {
        val v = c[p]
        if (v != BLACK && v != WHITE) continue
        for (i in 0 until 4) {
            val q = p + DIAG[i]
            if (c[q] == v && cid[q] != cid[p] && c[p + CROSS[i][0]] != 3 - v && c[p + CROSS[i][1]] != 3 - v) union(cid[p], cid[q])
        }
        for (d in DIRS) {
            val m = p + d
            val q = p + 2 * d
            if (q < 0 || q >= SIZE || c[m] != EMPTY || c[q] != v || cid[q] == cid[p]) continue
            val side = if (d == 1 || d == -1) W else 1
            if (c[m + side] != 3 - v || c[m - side] != 3 - v) union(cid[p], cid[q])
        }
    }
    val deadMark = IntArray(SIZE)
    for (g in chains) if (g.tac.status == "dead") for (s in g.stones) deadMark[s] = 1
    val regions = mutableListOf<Region>()
    val rid = IntArray(SIZE) { -1 }
    for (p in POINTS) {
        if ((c[p] != EMPTY && deadMark[p] == 0) || rid[p] >= 0) continue
        val pts = mutableListOf<Int>()
        val st = mutableListOf(p)
        val border = linkedSetOf<Int>()
        val id = regions.size
        var touch = 0
        rid[p] = id
        while (st.isNotEmpty()) {
            val q = st.removeAt(st.lastIndex)
            pts.add(q)
            for (d in DIRS) {
                val r = q + d
                val v = c[r]
                if (v == EDGE || rid[r] >= 0) continue
                if (v == EMPTY || deadMark[r] != 0) {
                    rid[r] = id
                    st.add(r)
                } else {
                    touch = touch or v
                    border.add(cid[r])
                }
            }
        }
        val empties = pts.filter { c[it] == EMPTY }
        regions.add(Region(empties, pts, touch, border.toList()))
    }
    for (r in regions) {
        if ((r.touch == BLACK || r.touch == WHITE) && r.all.size <= 12 && r.border.size > 1) {
            for (j in r.border) union(r.border[0], j)
        }
    }
    val inf = FloatArray(SIZE)
    val w = floatArrayOf(4f, 3f, 2f, 1f)
    for (p in POINTS) {
        val v = c[p]
        if ((v != BLACK && v != WHITE) || deadMark[p] != 0) continue
        val s = if (v == BLACK) 1f else -1f
        for (q in POINTS) {
            val d = abs(px(p) - px(q)) + abs(py(p) - py(q))
            if (d <= 3) inf[q] += s * w[d]
        }
    }
    val armies = mutableListOf<Army>()
    val aidOf = linkedMapOf<Int, Int>()
    val aid = IntArray(SIZE) { -1 }
    val benson = arrayOf<MutableSet<Int>?>(null, bensonAlive(b, BLACK), bensonAlive(b, WHITE))
    for (g in chains) {
        val r = find(g.id)
        if (!aidOf.containsKey(r)) {
            aidOf[r] = armies.size
            armies.add(Army(g.color, mutableListOf(), mutableListOf(), linkedSetOf(), mutableListOf(), 0.0, 0.0, 0, 3))
        }
        val ai = aidOf[r]!!
        val a = armies[ai]
        a.chains.add(g)
        a.stones.addAll(g.stones)
        for (l in g.libs) a.libs.add(l)
        for (s in g.stones) aid[s] = ai
    }
    fun eyeValue(r: Region, col: Int): Double {
        val n = r.pts.size
        val inR = r.all.toCollection(linkedSetOf())
        if (n == 0) return if (r.all.size >= 3) 1.0 else 0.5
        if (n == 1) return if (r.all.size == 1 && !isEyeish(b, r.pts[0], col)) 0.0 else 1.0
        if (n <= 3) return 1.0
        if (n == 4 && r.all.all { q -> DIRS.count { d -> inR.contains(q + d) } == 2 }) return 1.0
        if (n <= 5) return 1.5
        return 2.0
    }
    for (r in regions) {
        if ((r.touch != BLACK && r.touch != WHITE) || r.all.size > 12 || r.border.isEmpty()) continue
        val ai = aidOf[find(r.border[0])] ?: continue
        val a = armies[ai]
        a.regions.add(r)
        a.eyes += eyeValue(r, r.touch)
    }
    for (ai in armies.indices) {
        val a = armies[ai]
        val s = if (a.color == BLACK) 1f else -1f
        val inRegion = linkedSetOf<Int>()
        for (r in a.regions) for (q in r.all) inRegion.add(q)
        val near = linkedSetOf<Int>()
        for (p in a.stones) {
            for (q in POINTS) {
                if (c[q] == EMPTY && !inRegion.contains(q) && abs(px(p) - px(q)) + abs(py(p) - py(q)) <= 2) near.add(q)
            }
        }
        var terr = 0
        var space = 0
        for (q in near) {
            if (inf[q] * s >= 3f) terr++
            if (inf[q] * s >= -1f) space++
        }
        a.eyes = min(3.0, a.eyes)
        a.pot = min(1.5, terr / 6.0)
        a.space = space
        val allDead = a.chains.all { it.tac.status == "dead" }
        val unsettled = a.chains.any { it.tac.status != "safe" }
        if (a.stones.all { q -> benson[a.color]!!.contains(q) }) a.code = 6
        else if (allDead) a.code = 1
        else if (a.eyes >= 2 && !unsettled) a.code = 5
        else if (a.eyes + a.pot >= 2) a.code = 4
        else if (a.eyes + a.pot >= 1 || a.space >= 8 || a.libs.size >= 5) a.code = 3
        else if (unsettled || a.eyes + a.pot >= 0.5 || a.space >= 4) a.code = 2
        else a.code = 1
    }
    return Analysis(chains, cid, armies, aid, inf, regions)
}
fun suggest(b: Board): SuggestResult {
    val a = analyze(b)
    val col = b.turn
    val opp = 3 - col
    val map = linkedMapOf<Int, Suggestion>()
    val pen = linkedMapOf<Int, String>()
    val scratch = Board()
    fun add(p: Int, reason: String, value: Double, weight: Int) {
        if (p <= 0 || b.c[p] != EMPTY || !wouldBeLegal(b, p, col)) return
        val o = map[p]
        if (o == null || value > o.value) map[p] = Suggestion(reason, value, weight)
    }
    for (g in a.chains) {
        val t = g.tac
        val big = min(0.12, g.stones.size * 0.03)
        if (t.status == "safe") continue
        if (g.color == opp && t.attack != 0) add(t.attack, if (g.libs.size == 1) "capture" else "ladder", (if (t.status == "dead") 0.68 else 0.84) + big, 40)
        if (g.color == col && t.status == "unsettled" && t.defend != 0) add(t.defend, "save", 0.84 + big, 40)
        if (g.color == col && t.status == "dead") for (l in g.libs) pen[l] = "lost"
    }
    for (p in POINTS) {
        if (b.c[p] != EMPTY) continue
        val mine = linkedSetOf<Int>()
        val theirs = linkedSetOf<Int>()
        for (d in DIRS) {
            val v = b.c[p + d]
            if (v == col) mine.add(a.aid[p + d]) else if (v == opp) theirs.add(a.aid[p + d])
        }
        if (mine.size >= 2 && mine.any { a.armies[it].code <= 3 }) add(p, "connect", 0.62, 10)
        if (theirs.size >= 2 && theirs.any { a.armies[it].code <= 4 } && !isSelfAtari(b, p, col, scratch)) add(p, "cut", 0.6, 10)
    }
    for (army in a.armies) {
        if (army.code < 2 || army.code > 4) continue
        for (r in army.regions) {
            if (r.pts.size < 3 || r.pts.size > 6) continue
            val inR = r.all.toCollection(linkedSetOf())
            var vital = 0
            var best = -1
            for (q in r.pts) {
                val k = DIRS.count { d -> inR.contains(q + d) }
                if (k > best) {
                    best = k
                    vital = q
                }
            }
            add(vital, if (army.color == col) "eye" else "kill", 0.7, 15)
        }
        if (army.color == col && army.code <= 3 && army.libs.size <= 3) {
            for (l in army.libs) if (DIRS.count { d -> b.c[l + d] == EMPTY } >= 3) add(l, "run", 0.58, 8)
        }
    }
    if (b.moves <= 1) add(pt(4, 4), "center", 0.7, 20)
    if (b.moves <= 3) {
        for ((x, y) in listOf(2 to 4, 6 to 4, 4 to 2, 4 to 6, 2 to 2, 6 to 6, 2 to 6, 6 to 2)) add(pt(x, y), "approach", 0.58, 8)
    }
    for (p in map.keys) pen.remove(p)
    return SuggestResult(map, pen, a)
}
