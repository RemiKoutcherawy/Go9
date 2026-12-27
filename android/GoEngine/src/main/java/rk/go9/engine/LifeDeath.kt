package rk.go9.engine
private class BensonGroup(val stones: List<Int>, val libs: Set<Int>)
private class BensonRegion(val pts: List<Int>, val nb: Set<Int>)
private fun bensonGroups(board: Board, col: Int, gid: IntArray): List<BensonGroup> {
    val groups = mutableListOf<BensonGroup>()
    for (p in POINTS) {
        if (board.c[p] != col || gid[p] >= 0) continue
        val g = groupOf(board, p)
        for (s in g.stones) gid[s] = groups.size
        groups.add(BensonGroup(g.stones, g.libs.toSet()))
    }
    return groups
}
// Région sans pierre de col contenant p, avec les groupes de col qui la bordent.
private fun bensonRegion(c: IntArray, col: Int, gid: IntArray, seen: BooleanArray, p: Int): BensonRegion {
    val pts = mutableListOf<Int>()
    val st = mutableListOf(p)
    val nb = linkedSetOf<Int>()
    seen[p] = true
    while (st.isNotEmpty()) {
        val q = st.removeAt(st.lastIndex)
        pts.add(q)
        for (d in DIRS) {
            val r = q + d
            if (c[r] == col) {
                nb.add(gid[r])
            } else if (c[r] != EDGE && !seen[r]) {
                seen[r] = true
                st.add(r)
            }
        }
    }
    return BensonRegion(pts, nb)
}
fun bensonAlive(board: Board, col: Int): Set<Int> {
    val c = board.c
    val gid = IntArray(SIZE) { -1 }
    val groups = bensonGroups(board, col, gid)
    val seen = BooleanArray(SIZE)
    var live = POINTS.toList().mapNotNull { p -> if (c[p] == col || seen[p]) null else bensonRegion(c, col, gid, seen, p) }
    // Une région est vitale pour un groupe si tous ses points vides en sont des libertés.
    fun isVital(r: BensonRegion, g: Int) = r.nb.contains(g) && r.pts.all { q -> c[q] != EMPTY || groups[g].libs.contains(q) }
    var alive = groups.indices.toSet()
    do {
        val before = alive
        live = live.filter { r -> before.containsAll(r.nb) }
        alive = before.filter { g -> live.count { r -> isVital(r, g) } >= 2 }.toSet()
    } while (alive.size != before.size)
    return alive.flatMap { groups[it].stones }.toSet()
}
// Jouer col en p laisserait-il au plus une liberté, sans rien capturer ? b est remis en état.
private fun isSekiSelfAtari(b: Board, p: Int, col: Int): Boolean {
    b.c[p] = col
    val captures = DIRS.any { d -> b.c[p + d] == 3 - col && countLibs(b, p + d, 1) == 0 }
    val res = !captures && countLibs(b, p, 2) <= 1
    b.c[p] = EMPTY
    return res
}
fun sekiStones(c: IntArray): Set<Int> {
    val b = Board()
    System.arraycopy(c, 0, b.c, 0, SIZE)
    val seki = linkedSetOf<Int>()
    for (p in POINTS) {
        if (c[p] != EMPTY || touchMask(c, p) != 3) continue
        if (!isSekiSelfAtari(b, p, BLACK) || !isSekiSelfAtari(b, p, WHITE)) continue
        for (d in DIRS) if (isStone(c[p + d])) seki.addAll(groupOf(b, p + d).stones)
    }
    return seki
}
fun deadStones(board: Board, ownership: DoubleArray): Set<Int> {
    val dead = linkedSetOf<Int>()
    val seen = hashSetOf<Int>()
    val safe = bensonAlive(board, BLACK) + bensonAlive(board, WHITE)
    for (p in POINTS) {
        val v = board.c[p]
        if (!isStone(v) || seen.contains(p)) continue
        val g = groupOf(board, p)
        seen.addAll(g.stones)
        val avg = g.stones.sumOf { ownership[it] } / g.stones.size
        if (!safe.contains(p) && avg * colorSign(v) < -0.3) dead.addAll(g.stones)
    }
    return dead
}
fun deadStones(board: Board, ownership: FloatArray) = deadStones(board, DoubleArray(SIZE) { ownership[it].toDouble() })
fun deadStones(board: Board, ownership: List<Double>) = deadStones(board, DoubleArray(SIZE) { ownership[it] })
