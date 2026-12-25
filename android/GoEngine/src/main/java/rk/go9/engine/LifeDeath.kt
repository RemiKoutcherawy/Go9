package rk.go9.engine
private data class BensonRegion(val pts: List<Int>, val nb: MutableSet<Int>)
fun bensonAlive(board: Board, col: Int): MutableSet<Int> {
    val c = board.c
    val groups = linkedMapOf<Int, Group>()
    val gid = IntArray(SIZE) { -1 }
    val regions = mutableListOf<BensonRegion>()
    for (p in POINTS) {
        if (c[p] != col || gid[p] >= 0) continue
        val g = groupOf(board, p)
        val id = groups.size
        for (s in g.stones) gid[s] = id
        groups[id] = g
    }
    val rid = IntArray(SIZE) { -1 }
    for (p in POINTS) {
        if (c[p] == col || rid[p] >= 0) continue
        val pts = mutableListOf<Int>()
        val st = mutableListOf(p)
        val id = regions.size
        rid[p] = id
        while (st.isNotEmpty()) {
            val q = st.removeAt(st.lastIndex)
            pts.add(q)
            for (d in DIRS) {
                val r = q + d
                if (c[r] != col && c[r] != EDGE && rid[r] < 0) {
                    rid[r] = id
                    st.add(r)
                }
            }
        }
        val nb = linkedSetOf<Int>()
        for (q in pts) {
            for (d in DIRS) if (c[q + d] == col) nb.add(gid[q + d])
        }
        regions.add(BensonRegion(pts, nb))
    }
    val live = regions.indices.toCollection(linkedSetOf())
    var alive = groups.keys.toCollection(linkedSetOf())
    while (true) {
        for (i in live.toList()) if (regions[i].nb.any { !alive.contains(it) }) live.remove(i)
        val vital = linkedMapOf<Int, Int>()
        for (g in alive) vital[g] = 0
        for (i in live) {
            val r = regions[i]
            for (g in r.nb) {
                if (!alive.contains(g)) continue
                val libs = groups[g]!!.libs.toCollection(linkedSetOf())
                if (r.pts.all { q -> c[q] != EMPTY || libs.contains(q) }) vital[g] = vital[g]!! + 1
            }
        }
        val next = alive.filter { vital[it]!! >= 2 }.toCollection(linkedSetOf())
        if (next.size == alive.size) break
        alive = next
    }
    val res = linkedSetOf<Int>()
    for (g in alive) for (s in groups[g]!!.stones) res.add(s)
    return res
}
fun sekiStones(c: IntArray): MutableSet<Int> {
    val b = Board()
    System.arraycopy(c, 0, b.c, 0, SIZE)
    val seki = linkedSetOf<Int>()
    fun selfAtari(p: Int, col: Int): Boolean {
        b.c[p] = col
        var ok = true
        for (i in 0 until 4) {
            if (!ok) break
            val q = p + DIRS[i]
            if (b.c[q] == 3 - col && countLibs(b, q, 1) == 0) ok = false
        }
        val res = ok && countLibs(b, p, 2) <= 1
        b.c[p] = EMPTY
        return res
    }
    for (p in POINTS) {
        if (c[p] != EMPTY) continue
        var touch = 0
        for (i in 0 until 4) {
            val v = c[p + DIRS[i]]
            if (v == BLACK || v == WHITE) touch = touch or v
        }
        if (touch != 3 || !selfAtari(p, BLACK) || !selfAtari(p, WHITE)) continue
        for (i in 0 until 4) {
            val q = p + DIRS[i]
            if (c[q] == BLACK || c[q] == WHITE) for (s in groupOf(b, q).stones) seki.add(s)
        }
    }
    return seki
}
fun deadStones(board: Board, ownership: DoubleArray): MutableSet<Int> {
    val dead = linkedSetOf<Int>()
    val seen = linkedSetOf<Int>()
    val safe = arrayOf<MutableSet<Int>?>(null, bensonAlive(board, BLACK), bensonAlive(board, WHITE))
    for (p in POINTS) {
        val v = board.c[p]
        if ((v != BLACK && v != WHITE) || seen.contains(p)) continue
        val g = groupOf(board, p)
        for (s in g.stones) seen.add(s)
        var sum = 0.0
        for (s in g.stones) sum += ownership[s]
        val avg = sum / g.stones.size
        if (!safe[v]!!.contains(p) && if (v == BLACK) avg < -0.3 else avg > 0.3) for (s in g.stones) dead.add(s)
    }
    return dead
}
fun deadStones(board: Board, ownership: FloatArray) = deadStones(board, DoubleArray(SIZE) { ownership[it].toDouble() })
fun deadStones(board: Board, ownership: List<Double>) = deadStones(board, DoubleArray(SIZE) { ownership[it] })
