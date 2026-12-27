package rk.go9.engine
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.ln
import kotlin.math.sqrt
class CancelToken {
    private val cancelled = AtomicBoolean(false)
    val isCancelled: Boolean get() = cancelled.get()
    fun cancel() {
        cancelled.set(true)
    }
}
class Node(val move: Int, val color: Int, val parent: Node?) {
    var children: MutableList<Node>? = null
    var n = 0
    var w = 0
    var rn = 0
    var rw = 0
    var pn = 0
    var pw = 0.0
    var kn: SuggestResult? = null
}
data class SearchOptions(
    val komi: Double = 0.0,
    val playouts: Int = 5000,
    val timeMs: Double = 5000.0,
    val seed: Int = 12345,
    val history: Set<Int>? = null,
    val knowledge: Boolean = true,
    val cancel: CancelToken? = null
)
data class SearchResult(val root: Node, val ownership: FloatArray, val playouts: Int, val ms: Double)
internal fun prior(b: Board, p: Int, col: Int, scratch: Board, tacSet: Set<Int>, kn: SuggestResult?): Pair<Double, Int> {
    if (p == PASS) return if (b.moves > 30) 0.5 to 10 else 0.1 to 20
    val k = kn?.map?.get(p)
    if (k != null) return k.value to k.weight
    if (kn?.pen?.containsKey(p) == true) return 0.08 to 40
    var v = 0.5
    var wgt = 10
    if (tacSet.contains(p)) {
        v = 0.9
        wgt = 30
    }
    if (isSelfAtari(b, p, col, scratch)) {
        v = 0.1
        wgt = 30
    }
    val x = px(p)
    val y = py(p)
    val line = minOf(x, y, N - 1 - x, N - 1 - y)
    if (line == 0 && b.moves < 20) {
        v -= 0.15
        wgt += 10
    }
    if (b.last > PASS) {
        val d = kotlin.math.abs(px(b.last) - x) + kotlin.math.abs(py(b.last) - y)
        if (d <= 2) {
            v += 0.1
            wgt += 5
        }
    }
    return maxOf(0.02, minOf(0.98, v)) to wgt
}
internal fun expand(node: Node, b: Board, scratch: Board, history: Set<Int>?, kn: SuggestResult?) {
    val col = b.turn
    val tacSet = tacticalMoves(b, mutableListOf()).toCollection(linkedSetOf())
    node.children = mutableListOf()
    for (p in POINTS) {
        if (!wouldBeLegal(b, p, col) || isEyeish(b, p, col)) continue
        if (history != null && node.parent == null) {
            scratch.copyFrom(b)
            if (!play(scratch, p) || history.contains(scratch.hash)) continue
        }
        val ch = Node(p, col, node)
        val (pv, pw) = prior(b, p, col, scratch, tacSet, kn)
        ch.pn = pw
        ch.pw = pv * pw
        node.children!!.add(ch)
    }
    val ps = Node(PASS, col, node)
    val (pv, pw) = prior(b, PASS, col, scratch, tacSet, kn)
    ps.pn = pw
    ps.pw = pv * pw
    node.children!!.add(ps)
}
internal fun selectChild(node: Node): Node {
    var best: Node? = null
    var bv = -1.0
    val logn = ln((node.n + 1).toDouble())
    for (ch in node.children!!) {
        val n = ch.n + ch.pn
        val value = if (n != 0) (ch.w + ch.pw) / n else 0.5
        val beta = ch.rn / (ch.rn + n + ch.rn.toDouble() * n / 3000.0 + 1e-9)
        val rv = if (ch.rn != 0) ch.rw.toDouble() / ch.rn else 0.5
        val v = (1 - beta) * value + beta * rv + 0.15 * sqrt(logn / (ch.n + 1))
        if (v > bv) {
            bv = v
            best = ch
        }
    }
    return best!!
}
internal fun playout(b: Board, rng: Rng, scratch: Board, amaf: IntArray, own: IntArray) {
    var limit = 200
    while (b.passes < 2 && limit-- > 0) {
        val col = b.turn
        val p = playoutMove(b, rng, scratch)
        if (p != PASS && amaf[p] == 0) amaf[p] = col
        playOrPass(b, p)
    }
    areaOwner(b, own)
}
private fun advance(b: Board, node: Node, amaf: IntArray, path: MutableList<Node>) {
    playOrPass(b, node.move)
    if (node.move != PASS && amaf[node.move] == 0) amaf[node.move] = node.color
    path.add(node)
}
// Descend dans l'arbre en jouant sur b, puis ajoute un niveau à une feuille déjà visitée deux fois.
private fun descend(root: Node, b: Board, scratch: Board, amaf: IntArray, path: MutableList<Node>) {
    var node = root
    path.add(node)
    while (node.children != null && b.passes < 2) {
        node = selectChild(node)
        advance(b, node, amaf, path)
    }
    if (b.passes >= 2 || node.n < 2 || node.children != null) return
    expand(node, b, scratch, null, if (root.kn != null && node.parent === root) suggest(b) else null)
    advance(b, selectChild(node), amaf, path)
}
private fun backup(path: List<Node>, winner: Int, amaf: IntArray) {
    for (nd in path) {
        nd.n++
        if (nd.color == winner) nd.w++
        val children = nd.children ?: continue
        for (ch in children) {
            if (ch.move == PASS || amaf[ch.move] != ch.color) continue
            ch.rn++
            if (ch.color == winner) ch.rw++
        }
    }
}
fun search(root0: Board, opts: SearchOptions): SearchResult {
    val rng = Rng(opts.seed)
    val b = Board()
    val scratch = Board()
    val amaf = IntArray(SIZE)
    val own = IntArray(SIZE)
    val ownSum = DoubleArray(SIZE)
    val root = Node(PASS, 3 - root0.turn, null)
    val t0 = now()
    val path = mutableListOf<Node>()
    val capDiff = root0.caps[BLACK] - root0.caps[WHITE]
    var done = 0
    root.kn = if (opts.knowledge) suggest(root0) else null
    expand(root, root0, scratch, opts.history, root.kn)
    while (done < opts.playouts && (done % 64 != 0 || (now() - t0 < opts.timeMs && opts.cancel?.isCancelled != true))) {
        b.copyFrom(root0)
        amaf.fill(0)
        path.clear()
        descend(root, b, scratch, amaf, path)
        playout(b, rng, scratch, amaf, own)
        val score = japaneseScore(root0.c, capDiff, own) - opts.komi
        for (p in POINTS) ownSum[p] += colorSign(own[p]).toDouble()
        backup(path, if (score > 0) BLACK else WHITE, amaf)
        done++
    }
    val ownership = FloatArray(SIZE)
    for (p in POINTS) ownership[p] = (ownSum[p] / maxOf(1, done)).toFloat()
    return SearchResult(root, ownership, done, now() - t0)
}
fun estimateOwnership(board: Board, opts: SearchOptions): FloatArray {
    val b = board.clone()
    b.passes = 0
    return search(b, opts).ownership
}
