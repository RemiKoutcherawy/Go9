package rk.go9.engine
data class TerritoryResult(
    val territory: Map<Int, List<Int>>,
    val prisoners: IntArray,
    val black: Int,
    val white: Double,
    val margin: Double,
    val seki: List<Int>
)
const val OWNED = 0.3
fun territoryScore(board: Board, dead: Set<Int>, komi: Double, ownership: DoubleArray? = null): TerritoryResult {
    val c = board.c.copyOf()
    val terr = linkedMapOf(BLACK to mutableListOf<Int>(), WHITE to mutableListOf<Int>())
    val prisoners = intArrayOf(0, board.caps[1], board.caps[2])
    for (p in dead) {
        prisoners[3 - c[p]]++
        c[p] = EMPTY
    }
    val seki = sekiStones(c)
    val seen = IntArray(SIZE)
    val region = mutableListOf<Int>()
    for (p in POINTS) {
        if (c[p] != EMPTY || seen[p] != 0) continue
        region.clear()
        var touch = 0
        var inSeki = false
        val st = mutableListOf(p)
        seen[p] = 1
        while (st.isNotEmpty()) {
            val q = st.removeAt(st.lastIndex)
            region.add(q)
            for (d in DIRS) {
                val r = q + d
                val v = c[r]
                if (v == EMPTY && seen[r] == 0) {
                    seen[r] = 1
                    st.add(r)
                } else if (v == BLACK || v == WHITE) {
                    touch = touch or v
                    if (seki.contains(r)) inSeki = true
                }
            }
        }
        if (inSeki) continue
        if (touch == BLACK || touch == WHITE) terr[touch]!!.addAll(region)
        else if (ownership != null) for (q in region) {
            if (ownership[q] >= OWNED) terr[BLACK]!!.add(q)
            else if (ownership[q] <= -OWNED) terr[WHITE]!!.add(q)
        }
    }
    val blackTerritory = terr[BLACK]!!.size
    val whiteTerritory = terr[WHITE]!!.size
    val black = blackTerritory + prisoners[1]
    val white = (whiteTerritory + prisoners[2]).toDouble() + komi
    val margin = (blackTerritory + prisoners[1]).toDouble() - (whiteTerritory + prisoners[2]).toDouble() - komi
    return TerritoryResult(mapOf(BLACK to terr[BLACK]!!.toList(), WHITE to terr[WHITE]!!.toList()), prisoners, black, white, margin, seki.toList())
}
fun territoryScore(board: Board, dead: Set<Int>, komi: Double, ownership: FloatArray) = territoryScore(board, dead, komi, DoubleArray(SIZE) { ownership[it].toDouble() })
fun territoryScore(board: Board, dead: Set<Int>, komi: Double, ownership: List<Double>) = territoryScore(board, dead, komi, DoubleArray(SIZE) { ownership[it] })
fun estimateScore(board: Board, ownership: DoubleArray, komi: Double) = territoryScore(board, deadStones(board, ownership), komi, ownership).margin
fun estimateScore(board: Board, ownership: FloatArray, komi: Double) = estimateScore(board, DoubleArray(SIZE) { ownership[it].toDouble() }, komi)
