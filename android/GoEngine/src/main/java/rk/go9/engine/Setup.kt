package rk.go9.engine
class Rng(seed: Int) {
    private var s = if (seed == 0) 1 else seed
    fun next(): Double {
        s = s xor (s shl 13)
        s = s xor (s ushr 17)
        s = s xor (s shl 5)
        return (s.toLong() and 0xffffffffL) / 4294967296.0
    }
    operator fun invoke() = next()
}
fun makeRng(seed: Int) = Rng(seed)
fun makeRng(seed: Long) = Rng(seed.toInt())
val HANDICAP = mapOf(
    2 to listOf(2 to 6, 6 to 2),
    3 to listOf(2 to 6, 6 to 2, 6 to 6),
    4 to listOf(2 to 2, 6 to 2, 2 to 6, 6 to 6),
    5 to listOf(2 to 2, 6 to 2, 2 to 6, 6 to 6, 4 to 4),
    6 to listOf(2 to 2, 6 to 2, 2 to 6, 6 to 6, 2 to 4, 6 to 4),
    7 to listOf(2 to 2, 6 to 2, 2 to 6, 6 to 6, 2 to 4, 6 to 4, 4 to 4),
    8 to listOf(2 to 2, 4 to 2, 6 to 2, 2 to 4, 6 to 4, 2 to 6, 4 to 6, 6 to 6),
    9 to listOf(2 to 2, 4 to 2, 6 to 2, 2 to 4, 4 to 4, 6 to 4, 2 to 6, 4 to 6, 6 to 6)
)
fun placeHandicap(b: Board, n: Int): Board {
    val pts = HANDICAP[n] ?: emptyList()
    for ((x, y) in pts) {
        val p = pt(x, y)
        b.c[p] = BLACK
        b.hash = b.hash xor ZOB[BLACK * SIZE + p]
    }
    if (pts.isNotEmpty()) b.turn = WHITE
    return b
}
data class ReplayResult(val b: Board, val history: MutableSet<Int>)
fun replay(moves: List<Int>, stones: Int = 0): ReplayResult {
    val b = placeHandicap(Board(), stones)
    val history = linkedSetOf(b.hash)
    for (m in moves) {
        if (!play(b, m)) play(b, PASS)
        history.add(b.hash)
    }
    return ReplayResult(b, history)
}
