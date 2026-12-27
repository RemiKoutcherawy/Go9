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
private data class OpenRegion(val points: List<Int>, val touch: Int, val inSeki: Boolean)
private fun territoryRegion(c: IntArray, seki: Set<Int>, seen: BooleanArray, p: Int): OpenRegion {
    val region = mutableListOf<Int>()
    val st = mutableListOf(p)
    var touch = 0
    var inSeki = false
    seen[p] = true
    while (st.isNotEmpty()) {
        val q = st.removeAt(st.lastIndex)
        region.add(q)
        for (d in DIRS) {
            val r = q + d
            val v = c[r]
            if (v == EMPTY && !seen[r]) {
                seen[r] = true
                st.add(r)
            } else if (isStone(v)) {
                touch = touch or v
                if (seki.contains(r)) inSeki = true
            }
        }
    }
    return OpenRegion(region, touch, inSeki)
}
fun territoryScore(board: Board, dead: Set<Int>, komi: Double, ownership: DoubleArray? = null): TerritoryResult {
    val c = board.c.copyOf()
    val terr = linkedMapOf(BLACK to mutableListOf<Int>(), WHITE to mutableListOf<Int>())
    val prisoners = intArrayOf(0, board.caps[1], board.caps[2])
    for (p in dead) {
        prisoners[3 - c[p]]++
        c[p] = EMPTY
    }
    val seki = sekiStones(c)
    val seen = BooleanArray(SIZE)
    for (p in POINTS) {
        if (c[p] != EMPTY || seen[p]) continue
        val region = territoryRegion(c, seki, seen, p)
        if (region.inSeki) continue
        if (isStone(region.touch)) {
            terr[region.touch]!!.addAll(region.points)
        } else if (ownership != null) {
            terr[BLACK]!!.addAll(region.points.filter { ownership[it] >= OWNED })
            terr[WHITE]!!.addAll(region.points.filter { ownership[it] <= -OWNED })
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
