package rk.go9.engine
data class TacticalResult(val status: String, val attack: Int, val defend: Int)
internal var readBudget = 0
internal fun captureMove(b: Board, p: Int, depth: Int): Int {
    val libs = countLibs(b, p, 3)
    val lib = lastLib
    if (libs == 1) return if (wouldBeLegal(b, lib, b.turn)) lib else 0
    if (libs > 2 || depth <= 0) return 0
    readBudget--
    if (readBudget < 0) return 0
    for (m in groupOf(b, p).libs) {
        val t = b.clone()
        if (!play(t, m) || t.c[p] == EMPTY) continue
        if (escapeMove(t, p, depth - 1) == 0) return m
    }
    return 0
}
// Libertés du groupe, puis prises des groupes adverses en atari à son contact.
private fun escapeCandidates(b: Board, g: Group): List<Int> {
    val cands = g.libs.toMutableList()
    for (s in g.stones) {
        for (d in DIRS) {
            if (b.c[s + d] == 3 - g.color && countLibs(b, s + d, 2) == 1) cands.add(lastLib)
        }
    }
    return cands
}
internal fun escapeMove(b: Board, p: Int, depth: Int): Int {
    val g = groupOf(b, p)
    if (g.libs.size >= 3 || depth <= 0) return -1
    readBudget--
    if (readBudget < 0) return -1
    for (m in escapeCandidates(b, g)) {
        val t = b.clone()
        if (!play(t, m) || t.c[p] == EMPTY) continue
        val l = countLibs(t, p, 3)
        if (l >= 3 || (l == 2 && captureMove(t, p, depth - 1) == 0)) return m
    }
    return 0
}
fun tactical(b: Board, p: Int): TacticalResult {
    val col = b.c[p]
    if (countLibs(b, p, 4) >= 4) return TacticalResult("safe", 0, 0)
    val a = b.clone()
    a.ko = if (b.turn == 3 - col) b.ko else 0
    a.turn = 3 - col
    readBudget = 400
    val attack = captureMove(a, p, 30)
    if (attack == 0) return TacticalResult("safe", 0, 0)
    val d = b.clone()
    d.ko = if (b.turn == col) b.ko else 0
    d.turn = col
    readBudget = 400
    val defend = escapeMove(d, p, 30)
    return TacticalResult(if (defend != 0) "unsettled" else "dead", attack, if (defend > 0) defend else 0)
}
