package rk.go9.engine
class Board {
    val c = IntArray(SIZE) { EDGE }
    var ko = 0
    var turn = BLACK
    val caps = intArrayOf(0, 0, 0)
    var hash = 0
    var last = 0
    var last2 = 0
    var passes = 0
    var moves = 0
    init {
        for (p in POINTS) c[p] = EMPTY
    }
    fun clone(): Board {
        val b = Board()
        b.copyFrom(this)
        return b
    }
    fun copyFrom(o: Board) {
        System.arraycopy(o.c, 0, c, 0, SIZE)
        ko = o.ko
        turn = o.turn
        caps[1] = o.caps[1]
        caps[2] = o.caps[2]
        hash = o.hash
        last = o.last
        last2 = o.last2
        passes = o.passes
        moves = o.moves
    }
}
fun pt(x: Int, y: Int) = (y + 1) * W + x + 1
fun px(p: Int) = p % W - 1
fun py(p: Int) = p / W - 1
