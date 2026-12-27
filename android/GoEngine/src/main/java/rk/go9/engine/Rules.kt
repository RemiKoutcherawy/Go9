package rk.go9.engine
internal val mark = LongArray(SIZE)
internal val stack = IntArray(SIZE)
internal var stamp = 1L
internal var lastLib = 0
internal var groupSize = 0
internal fun nextStamp(): Long {
    stamp++
    if (stamp == 0xffffffffL) {
        mark.fill(0L)
        stamp = 1L
    }
    return stamp
}
data class Group(val color: Int, val stones: MutableList<Int>, val libs: MutableList<Int>)
internal fun countLibs(b: Board, p: Int, max: Int): Int {
    val col = b.c[p]
    val s = nextStamp()
    var sp = 0
    var libs = 0
    groupSize = 0
    stack[sp++] = p
    mark[p] = s
    while (sp != 0) {
        val q = stack[--sp]
        groupSize++
        for (i in 0 until 4) {
            val r = q + DIRS[i]
            if (mark[r] == s) continue
            val v = b.c[r]
            if (v == EMPTY) {
                mark[r] = s
                lastLib = r
                libs++
                if (libs >= max) return libs
            } else if (v == col) {
                mark[r] = s
                stack[sp++] = r
            }
        }
    }
    return libs
}
internal fun groupOf(b: Board, p: Int): Group {
    val col = b.c[p]
    val s = nextStamp()
    val stones = mutableListOf<Int>()
    val libs = mutableListOf<Int>()
    var sp = 0
    stack[sp++] = p
    mark[p] = s
    while (sp != 0) {
        val q = stack[--sp]
        stones.add(q)
        for (i in 0 until 4) {
            val r = q + DIRS[i]
            if (mark[r] == s) continue
            val v = b.c[r]
            if (v == EMPTY) {
                mark[r] = s
                libs.add(r)
            } else if (v == col) {
                mark[r] = s
                stack[sp++] = r
            }
        }
    }
    return Group(col, stones, libs)
}
internal fun removeGroup(b: Board, p: Int): Int {
    val col = b.c[p]
    val z = col * SIZE
    var sp = 0
    var n = 0
    stack[sp++] = p
    b.c[p] = EMPTY
    b.hash = b.hash xor ZOB[z + p]
    while (sp != 0) {
        val q = stack[--sp]
        n++
        for (i in 0 until 4) {
            val r = q + DIRS[i]
            if (b.c[r] == col) {
                b.c[r] = EMPTY
                b.hash = b.hash xor ZOB[z + r]
                stack[sp++] = r
            }
        }
    }
    return n
}
fun play(b: Board, p: Int): Boolean {
    val col = b.turn
    val opp = 3 - col
    if (p == PASS) {
        b.ko = 0
        b.passes++
        b.turn = opp
        b.last2 = b.last
        b.last = PASS
        b.moves++
        return true
    }
    if (b.c[p] != EMPTY || p == b.ko) return false
    b.c[p] = col
    var captured = 0
    var capPt = 0
    for (i in 0 until 4) {
        val q = p + DIRS[i]
        if (b.c[q] == opp && countLibs(b, q, 1) == 0) {
            captured += removeGroup(b, q)
            capPt = q
        }
    }
    if (captured == 0 && countLibs(b, p, 1) == 0) {
        b.c[p] = EMPTY
        return false
    }
    b.hash = b.hash xor ZOB[col * SIZE + p]
    b.ko = 0
    if (captured == 1 && countLibs(b, p, 2) == 1 && groupSize == 1) b.ko = capPt
    b.caps[col] += captured
    b.turn = opp
    b.last2 = b.last
    b.last = p
    b.passes = 0
    b.moves++
    return true
}
internal fun playOrPass(b: Board, p: Int) {
    if (!play(b, p)) play(b, PASS)
}
fun wouldBeLegal(b: Board, p: Int, col: Int): Boolean {
    if (b.c[p] != EMPTY || p == b.ko) return false
    for (i in 0 until 4) {
        val q = p + DIRS[i]
        val v = b.c[q]
        if (v == EMPTY) return true
        if (v == EDGE) continue
        val l = countLibs(b, q, 2)
        if (if (v == col) l >= 2 else l == 1) return true
    }
    return false
}
fun isEyeish(b: Board, p: Int, col: Int): Boolean {
    for (i in 0 until 4) {
        val v = b.c[p + DIRS[i]]
        if (v != col && v != EDGE) return false
    }
    var bad = 0
    var edge = 0
    for (i in 0 until 4) {
        val v = b.c[p + DIAG[i]]
        if (v == EDGE) edge = 1 else if (v == 3 - col) bad++
    }
    return bad + edge < 2
}
internal fun countEmpty(b: Board, p: Int): Int {
    var empties = 0
    for (i in 0 until 4) if (b.c[p + DIRS[i]] == EMPTY) empties++
    return empties
}
internal fun isSelfAtari(b: Board, p: Int, col: Int, scratch: Board): Boolean {
    if (countEmpty(b, p) >= 2) return false
    scratch.copyFrom(b)
    scratch.turn = col
    if (!play(scratch, p)) return true
    return countLibs(scratch, p, 2) == 1 && groupSize >= 2
}
// Ajoute à out les prises de groupes opp en atari au contact des pierres données.
private fun addCounterCaptures(b: Board, stones: List<Int>, opp: Int, out: MutableList<Int>) {
    for (s in stones) {
        for (j in 0 until 4) {
            val r = s + DIRS[j]
            if (b.c[r] == opp && countLibs(b, r, 2) == 1) out.add(lastLib)
        }
    }
}
internal fun tacticalMoves(b: Board, out: MutableList<Int>): MutableList<Int> {
    val col = b.turn
    val opp = 3 - col
    out.clear()
    if (b.last <= PASS) return out
    for (i in -1 until 4) {
        val q = if (i < 0) b.last else b.last + DIRS[i]
        if (b.c[q] == opp && countLibs(b, q, 2) == 1) out.add(lastLib)
    }
    for (i in 0 until 4) {
        val q = b.last + DIRS[i]
        if (b.c[q] != col || countLibs(b, q, 2) != 1) continue
        val g = groupOf(b, q)
        val esc = g.libs[0]
        addCounterCaptures(b, g.stones, opp, out)
        if (countEmpty(b, esc) >= 2) out.add(esc)
    }
    return out
}
internal val tacBuf = mutableListOf<Int>()
internal fun playoutMove(b: Board, rng: Rng, scratch: Board): Int {
    val col = b.turn
    val tac = tacticalMoves(b, tacBuf)
    for (i in tac.indices) if (wouldBeLegal(b, tac[i], col) && !isSelfAtari(b, tac[i], col, scratch)) return tac[i]
    val start = (rng() * 81).toInt()
    for (k in 0 until 81) {
        val p = POINTS[(start + k) % 81]
        if (b.c[p] != EMPTY || isEyeish(b, p, col) || !wouldBeLegal(b, p, col)) continue
        if (isSelfAtari(b, p, col, scratch) && rng() < 0.9) continue
        return p
    }
    return PASS
}
// Couleurs au contact de p : 0, BLACK, WHITE, ou 3 pour les deux.
internal fun touchMask(c: IntArray, p: Int): Int {
    var touch = 0
    for (i in 0 until 4) {
        val v = c[p + DIRS[i]]
        if (isStone(v)) touch = touch or v
    }
    return touch
}
internal fun isStone(v: Int) = v == BLACK || v == WHITE
internal fun colorSign(color: Int) = when (color) {
    BLACK -> 1
    WHITE -> -1
    else -> 0
}
internal fun areaOwner(b: Board, own: IntArray): IntArray {
    for (p in POINTS) {
        if (b.c[p] != EMPTY) {
            own[p] = b.c[p]
            continue
        }
        val touch = touchMask(b.c, p)
        own[p] = if (touch == 3) EMPTY else touch
    }
    return own
}
internal fun japaneseScore(rootC: IntArray, capDiff: Int, own: IntArray): Double {
    var s = capDiff.toDouble()
    for (p in POINTS) {
        val r = rootC[p]
        val o = own[p]
        val v = colorSign(o)
        if (r == EMPTY) s += v
        else if (o != r) s += v - colorSign(r)
    }
    return s
}
