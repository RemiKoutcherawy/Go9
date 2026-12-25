package rk.go9.engine
import kotlin.concurrent.thread
import kotlin.test.Test
import kotlin.test.assertTrue
class ConcurrencyTests {
    @Test
    fun cancelStopsSearch() {
        val token = CancelToken()
        thread { Thread.sleep(50); token.cancel() }
        val result = search(Board(), SearchOptions(komi = 6.5, playouts = 100_000_000, timeMs = 20000.0, cancel = token))
        assertTrue(token.isCancelled)
        assertTrue(result.playouts < 100_000_000)
        assertTrue(result.ms < 5000.0)
    }
}
