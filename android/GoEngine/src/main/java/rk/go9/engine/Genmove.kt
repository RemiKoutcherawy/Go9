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
private fun settled(ownership: FloatArray, p: Int) = abs(ownership[p].toDouble()) > 0.9
private fun captureReply(board: Board, ownership: FloatArray): Int {
    val col = board.turn
    for (p in POINTS) {
        if (board.c[p] != 3 - col || settled(ownership, p) || countLibs(board, p, 2) != 1) continue
        val lib = lastLib
        if (wouldBeLegal(board, lib, col)) return lib
    }
    return 0
}
// Prise d'un groupe adverse en atari au contact des pierres données.
private fun counterCapture(board: Board, stones: List<Int>): Int {
    val col = board.turn
    for (s in stones) {
        for (d in DIRS) {
            val q = s + d
            if (board.c[q] != 3 - col || countLibs(board, q, 2) != 1) continue
            val cap = lastLib
            if (wouldBeLegal(board, cap, col)) return cap
        }
    }
    return 0
}
private fun rescueReply(board: Board, ownership: FloatArray): Int {
    val col = board.turn
    val scratch = Board()
    for (p in POINTS) {
        if (board.c[p] != col || settled(ownership, p) || countLibs(board, p, 2) != 1) continue
        val lib = lastLib
        if (wouldBeLegal(board, lib, col) && !isSelfAtari(board, lib, col, scratch)) return lib
        val cap = counterCapture(board, groupOf(board, p).stones)
        if (cap != 0) return cap
    }
    return 0
}
internal fun urgentReply(board: Board, ownership: FloatArray): Int {
    val capture = captureReply(board, ownership)
    return if (capture != 0) capture else rescueReply(board, ownership)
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
private fun winrate(c: Node?) = if (c != null && c.n != 0) c.w.toDouble() / c.n else 0.0
// Après une passe adverse : le coup urgent s'il existe, une passe si plus rien n'est disputé, sinon null pour jouer normalement.
private fun replyToPass(board: Board, ownership: FloatArray): Int? {
    val urg = urgentReply(board, ownership)
    if (urg != 0) return urg
    val empties = POINTS.filter { board.c[it] == EMPTY }
    val settledRatio = empties.count { abs(ownership[it].toDouble()) > 0.7 }.toDouble() / maxOf(1, empties.size)
    fun dame(p: Int) = touchMask(board.c, p) == 3
    val contested = empties.any { p -> !isEyeish(board, p, board.turn) && !dame(p) && abs(ownership[p].toDouble()) < 0.6 }
    return if (!contested || settledRatio > 0.7) PASS else null
}
// Tirage parmi les huit premiers coups, au prorata de leurs visites adoucies par temp.
private fun drawMove(moves: List<Node>, temp: Double, rng: Rng): Node {
    val cand = moves.take(8)
    val ws = cand.map { it.n.toDouble().pow(1.0 / temp) }
    var r = rng() * ws.sum()
    for (i in cand.indices) {
        r -= ws[i]
        if (r <= 0) return cand[i]
    }
    return moves[0]
}
private fun chooseBlunder(board: Board, moves: List<Node>, rng: Rng): Node? {
    val legal = moves.filter { !isEyeish(board, it.move, board.turn) }
    return if (legal.isEmpty()) null else legal[(rng() * legal.size).toInt()]
}
private fun searchOptions(opts: GenmoveOptions, strength: Strength) = SearchOptions(
    komi = opts.komi ?: 0.0,
    playouts = opts.playouts ?: strength.playouts,
    timeMs = opts.timeMs ?: MOVE_TIME,
    seed = opts.seed ?: 12345,
    history = opts.history,
    knowledge = opts.knowledge ?: true,
    cancel = opts.cancel
)
private fun passIsEnough(board: Board, passNode: Node?, best: Node, ownership: FloatArray) =
    passNode != null && passNode.n >= 20 && board.moves > 16 && settled(ownership, best.move) && winrate(passNode) >= winrate(best) - 0.05
private fun shouldResign(board: Board, opts: GenmoveOptions, rootWin: Double, ownership: FloatArray): Boolean {
    if (opts.resign == false || board.moves < 30 || rootWin >= 0.2) return false
    return estimateScore(board, ownership, opts.komi ?: 0.0) * colorSign(board.turn) <= -10.0
}
fun genmove(board: Board, opts: GenmoveOptions): GenmoveResult {
    val strength = strengthOf(opts.level ?: (STRENGTHS.size - 1))
    val rng = Rng((opts.seed ?: 7) xor 0x5bd1e995)
    val res = search(board, searchOptions(opts, strength))
    val root = res.root
    val children = root.children!!
    // Tri stable : à visites égales, l'ordre des enfants est conservé.
    val moves = children.filter { it.n > 0 && it.move != PASS }.sortedByDescending { it.n }
    val rootWin = if (root.n != 0) 1.0 - root.w.toDouble() / root.n else 0.5
    fun out(move: Int, chance: Double? = null, reason: String? = null, resign: Boolean? = null) = GenmoveResult(res.ownership, res.playouts, res.ms, rootWin, move, chance, reason, resign)
    fun chosen(c: Node) = out(c.move, winrate(c), root.kn?.map?.get(c.move)?.reason ?: "")
    if (moves.isEmpty()) return out(PASS)
    var best = moves[0]
    val reply = if (board.last == PASS && board.passes == 1) replyToPass(board, res.ownership) else null
    if (reply != null) return out(reply)
    if (passIsEnough(board, children.firstOrNull { it.move == PASS }, best, res.ownership)) return out(PASS)
    if (shouldResign(board, opts, rootWin, res.ownership)) return out(PASS, resign = true)
    val capture = if (strength.temp > 0) safeUrgent(board, opts.history) else 0
    val urgent = moves.firstOrNull { it.move == capture }
    if (urgent != null && winrate(urgent) >= winrate(best) - 0.05) return chosen(urgent)
    if (strength.temp > 0) best = drawMove(moves, strength.temp, rng)
    if (rng() < strength.blunder) best = chooseBlunder(board, moves, rng) ?: best
    return chosen(best)
}
