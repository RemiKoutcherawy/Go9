package rk.go9.engine
import kotlin.math.abs
import kotlin.math.pow
data class Strength(val playouts: Int, val temp: Double, val blunder: Double)
val STRENGTHS = listOf(
    Strength(300, 2.0, 0.24),
    Strength(500, 1.2, 0.12),
    Strength(800, 0.6, 0.04),
    Strength(1500, 0.0, 0.0),
    Strength(3000, 0.0, 0.0),
    Strength(6000, 0.0, 0.0),
    Strength(15000, 0.0, 0.0),
    Strength(50000, 0.0, 0.0)
)
const val MOVE_TIME = 5000.0
fun strengthOf(i: Int) = STRENGTHS[maxOf(0, minOf(STRENGTHS.size - 1, i))]
data class GenmoveOptions(
    val komi: Double? = null,
    val level: Int? = null,
    val playouts: Int? = null,
    val timeMs: Double? = null,
    val seed: Int? = null,
    val history: Set<Int>? = null,
    val knowledge: Boolean? = null,
    val resign: Boolean? = null,
    val cancel: CancelToken? = null
)
data class GenmoveResult(
    val ownership: FloatArray,
    val playouts: Int,
    val ms: Double,
    val winrate: Double,
    val move: Int,
    val chance: Double? = null,
    val reason: String? = null,
    val resign: Boolean? = null
)
internal fun urgentReply(board: Board, ownership: FloatArray): Int {
    val col = board.turn
    val opp = 3 - col
    val scratch = Board()
    fun settled(p: Int) = abs(ownership[p].toDouble()) > 0.9
    for (p in POINTS) {
        if (board.c[p] != opp || settled(p) || countLibs(board, p, 2) != 1) continue
        val lib = lastLib
        if (wouldBeLegal(board, lib, col)) return lib
    }
    for (p in POINTS) {
        if (board.c[p] != col || settled(p) || countLibs(board, p, 2) != 1) continue
        val lib = lastLib
        if (wouldBeLegal(board, lib, col) && !isSelfAtari(board, lib, col, scratch)) return lib
        val g = groupOf(board, p)
        for (s in g.stones) {
            for (d in DIRS) {
                val q = s + d
                if (board.c[q] != opp || countLibs(board, q, 2) != 1) continue
                val cap = lastLib
                if (wouldBeLegal(board, cap, col)) return cap
            }
        }
    }
    return 0
}
internal fun safeUrgent(board: Board, history: Set<Int>?): Int {
    val col = board.turn
    val opp = 3 - col
    val scratch = Board()
    val seen = linkedSetOf<Int>()
    fun repeat(p: Int): Boolean {
        if (history == null) return false
        scratch.copyFrom(board)
        scratch.turn = col
        return !play(scratch, p) || history.contains(scratch.hash)
    }
    for (p in POINTS) {
        if (board.c[p] != opp || countLibs(board, p, 2) != 1) continue
        val lib = lastLib
        if (seen.contains(lib) || !wouldBeLegal(board, lib, col) || repeat(lib)) continue
        seen.add(lib)
        val captured = groupOf(board, p).stones.size
        scratch.copyFrom(board)
        scratch.turn = col
        if (!play(scratch, lib)) continue
        if (countLibs(scratch, lib, 2) >= 2 || captured >= 2) return lib
    }
    return 0
}
fun genmove(board: Board, opts: GenmoveOptions): GenmoveResult {
    val strength = strengthOf(opts.level ?: (STRENGTHS.size - 1))
    val rng = Rng((opts.seed ?: 7) xor 0x5bd1e995)
    val res = search(board, SearchOptions(
        komi = opts.komi ?: 0.0,
        playouts = opts.playouts ?: strength.playouts,
        timeMs = opts.timeMs ?: MOVE_TIME,
        seed = opts.seed ?: 12345,
        history = opts.history,
        knowledge = opts.knowledge ?: true,
        cancel = opts.cancel
    ))
    val col = board.turn
    val sign = if (col == BLACK) 1.0 else -1.0
    val root = res.root
    val kids = root.children!!.mapIndexedNotNull { index, node ->
        if (node.n > 0) IndexedValue(index, node) else null
    }.sortedWith(compareByDescending<IndexedValue<Node>> { it.value.n }.thenBy { it.index }).map { it.value }
    val passNode = root.children!!.firstOrNull { it.move == PASS }
    val moves = kids.filter { it.move != PASS }
    fun winrate(c: Node?) = if (c != null && c.n != 0) c.w.toDouble() / c.n else 0.0
    val rootWin = if (root.n != 0) 1.0 - root.w.toDouble() / root.n else 0.5
    fun out(move: Int, chance: Double? = null, reason: String? = null, resign: Boolean? = null) = GenmoveResult(res.ownership, res.playouts, res.ms, rootWin, move, chance, reason, resign)
    if (moves.isEmpty()) return out(PASS)
    var best = moves[0]
    fun settled(p: Int) = abs(res.ownership[p].toDouble()) > 0.9
    val ownershipDouble = DoubleArray(SIZE) { res.ownership[it].toDouble() }
    val ownScore = estimateScore(board, ownershipDouble, opts.komi ?: 0.0) * sign
    val empties = POINTS.filter { board.c[it] == EMPTY }
    val settledRatio = empties.count { abs(res.ownership[it].toDouble()) > 0.7 }.toDouble() / maxOf(1, empties.size)
    if (board.last == PASS && board.passes == 1) {
        val urg = urgentReply(board, res.ownership)
        if (urg != 0) return out(urg)
        fun dame(p: Int): Boolean {
            var bl = false
            var wh = false
            for (i in 0 until 4) {
                val v = board.c[p + DIRS[i]]
                if (v == BLACK) bl = true else if (v == WHITE) wh = true
            }
            return bl && wh
        }
        val contested = POINTS.any { p -> board.c[p] == EMPTY && !isEyeish(board, p, col) && !dame(p) && abs(res.ownership[p].toDouble()) < 0.6 }
        if (!contested || settledRatio > 0.7) return out(PASS)
    }
    if (passNode != null && passNode.n >= 20 && board.moves > 16 && settled(best.move) && winrate(passNode) >= winrate(best) - 0.05) return out(PASS)
    if (opts.resign != false && board.moves >= 30 && rootWin < 0.2 && ownScore <= -10.0) return out(PASS, resign = true)
    val capture = if (strength.temp > 0) safeUrgent(board, opts.history) else 0
    val urgent = if (capture != 0) moves.firstOrNull { it.move == capture } else null
    fun chosen(c: Node) = out(c.move, winrate(c), root.kn?.map?.get(c.move)?.reason ?: "")
    if (urgent != null && winrate(urgent) >= winrate(best) - 0.05) return chosen(urgent)
    if (strength.temp > 0) {
        val cand = moves.take(8)
        val ws = cand.map { it.n.toDouble().pow(1.0 / strength.temp) }
        val tot = ws.sum()
        var r = rng() * tot
        for (i in cand.indices) {
            r -= ws[i]
            if (r <= 0) {
                best = cand[i]
                break
            }
        }
    }
    if (rng() < strength.blunder) {
        val legal = moves.filter { !isEyeish(board, it.move, col) }
        if (legal.isNotEmpty()) best = legal[(rng() * legal.size).toInt()]
    }
    return chosen(best)
}
