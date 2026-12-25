package rk.go9.engine
import java.util.concurrent.Callable
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread
import org.junit.After
import org.junit.Before
import kotlin.test.Test
import kotlin.test.assertTrue
class ConcurrencyTests {
    @Before
    fun setUp() {
        setClock { 0.0 }
    }
    @After
    fun tearDown() {
        setClock { System.currentTimeMillis().toDouble() }
    }
    @Test
    fun cancelStopsSearch() {
        val token = CancelToken()
        thread { Thread.sleep(50); token.cancel() }
        val result = search(Board(), SearchOptions(komi = 6.5, playouts = 100_000_000, timeMs = 20000.0, cancel = token))
        assertTrue(token.isCancelled)
        assertTrue(result.playouts < 100_000_000)
        assertTrue(result.ms < 5000.0)
    }
    @Test
    fun parallelSearchesMatchSerial() {
        val moves = listOf(pt(4, 4), pt(2, 2), pt(6, 2), pt(6, 6), pt(2, 6), pt(3, 5))
        val executor = Executors.newSingleThreadExecutor()
        val callers = Executors.newFixedThreadPool(8)
        fun run(i: Int): FloatArray = executor.submit(Callable {
            val board = replay(moves).b
            search(board, SearchOptions(komi = 6.5, playouts = 1000, timeMs = 60000.0, seed = i + 1)).ownership
        }).get(30, TimeUnit.SECONDS)
        try {
            val serial = (0 until 8).map(::run)
            val futures = (0 until 8).map { i -> callers.submit(Callable { run(i) }) }
            for (i in 0 until 8) assertTrue(futures[i].get(30, TimeUnit.SECONDS).contentEquals(serial[i]))
        } finally {
            callers.shutdownNow()
            executor.shutdownNow()
        }
    }
}
