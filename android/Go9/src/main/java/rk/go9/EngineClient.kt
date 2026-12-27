package rk.go9
import android.os.Handler
import android.os.Looper
import java.util.concurrent.CancellationException
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger
import rk.go9.engine.AnswerRequest
import rk.go9.engine.AnswerResult
import rk.go9.engine.CancelToken
import rk.go9.engine.answer
data class EngineResponse(val id: Int, val result: AnswerResult)
class EngineClient {
    private val executor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "Go9Engine").apply { isDaemon = true }
    }
    private val main = Handler(Looper.getMainLooper())
    private val sequence = AtomicInteger(0)
    private val active = ConcurrentHashMap<Int, CancelToken>()
    // Rend la main au fil principal ; une requête annulée entre-temps reste sans suite.
    private fun finish(id: Int, token: CancelToken, action: () -> Unit) {
        main.post {
            active.remove(id)
            if (!token.isCancelled) action()
        }
    }
    private fun <T> enqueue(task: (Int, CancelToken) -> T, success: (Int, T) -> Unit, failure: (Int, Throwable) -> Unit): Int {
        val id = sequence.incrementAndGet()
        val token = CancelToken()
        active[id] = token
        try {
            executor.execute {
                if (token.isCancelled) {
                    active.remove(id)
                    return@execute
                }
                try {
                    val value = task(id, token)
                    finish(id, token) { success(id, value) }
                } catch (error: Throwable) {
                    finish(id, token) { if (error !is CancellationException) failure(id, error) }
                }
            }
        } catch (error: Throwable) {
            active.remove(id)
            main.post { if (!token.isCancelled) failure(id, error) }
        }
        return id
    }
    fun <T> submit(task: () -> T, success: (T) -> Unit, failure: (Throwable) -> Unit): Int = enqueue({ _, _ -> task() }, { _, value -> success(value) }, { _, error -> failure(error) })
    fun ask(request: AnswerRequest, success: (EngineResponse) -> Unit, failure: (Throwable) -> Unit): Int = enqueue({ id, token ->
        answer(request.copy(id = id, cancel = token))
    }, { id, result -> success(EngineResponse(id, result)) }, { _, error -> failure(error) })
    fun cancel(id: Int?) {
        if (id != null) active.remove(id)?.cancel()
    }
    fun cancelAll() {
        for (token in active.values) token.cancel()
        active.clear()
    }
    fun close() {
        cancelAll()
        executor.shutdownNow()
    }
    companion object {
        fun makeSeed(): Int = ((System.currentTimeMillis() and 0xffffffL) or 1L).toInt()
    }
}
