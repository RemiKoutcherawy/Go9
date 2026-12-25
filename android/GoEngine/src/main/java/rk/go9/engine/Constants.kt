package rk.go9.engine
const val N = 9
const val W = N + 2
const val SIZE = W * W
const val PASS = 0
const val EMPTY = 0
const val BLACK = 1
const val WHITE = 2
const val EDGE = 3
val DIRS = intArrayOf(1, -1, W, -W)
val DIAG = intArrayOf(W + 1, W - 1, 1 - W, -1 - W)
val CROSS = arrayOf(intArrayOf(1, W), intArrayOf(-1, W), intArrayOf(1, -W), intArrayOf(-1, -W))
val POINTS = IntArray(N * N) { i -> (i / N + 1) * W + i % N + 1 }
val ZOB = IntArray(SIZE * 3).also { table ->
    var s = 0x9e3779b9L.toInt()
    for (i in table.indices) {
        s = s xor (s shl 13)
        s = s xor (s ushr 17)
        s = s xor (s shl 5)
        table[i] = s
    }
}
internal var clockFunction: () -> Double = { System.currentTimeMillis().toDouble() }
fun setClock(f: () -> Double) {
    clockFunction = f
}
internal fun now() = clockFunction()
