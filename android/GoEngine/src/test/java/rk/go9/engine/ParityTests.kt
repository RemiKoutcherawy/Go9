package rk.go9.engine
import org.junit.After
import org.junit.Before
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
class ParityTests {
    @Before
    fun setUp() {
        setClock { 0.0 }
    }
    @After
    fun tearDown() {
        setClock { System.currentTimeMillis().toDouble() }
    }
    @Test
    fun parityWithJs() {
        val parity = JsonParser(resource("parity_games.json")).parse().obj()
        val games = parity["games"]!!.arr()
        assertEquals(20, games.size)
        var totalTurns = 0
        var totalMismatches = 0
        for ((gameIndex, gameValue) in games.withIndex()) {
            val game = gameValue.obj()
            val seed = game["seed"]!!.long().toInt()
            val level = game["level"]!!.int()
            val stones = game["stones"]!!.int()
            val komi = game["komi"]!!.double()
            val expectedMoves = game["moves"]!!.arr().map { it.int() }
            val resignAt = game["resignAt"]!!.int()
            val movesSoFar = mutableListOf<Int>()
            for (turn in expectedMoves.indices) {
                val result = answer(AnswerRequest(kind = "move", moves = movesSoFar.toList(), komi = komi, level = level, stones = stones, seed = seed))
                assertTrue(result is AnswerResult.Move)
                val generated = (result as AnswerResult.Move).result
                val expected = expectedMoves[turn]
                totalTurns++
                if (generated.move != expected) {
                    totalMismatches++
                    throw AssertionError("partie $gameIndex tour $turn : Kotlin=${coord(generated.move)} JS=${coord(expected)} moves=$movesSoFar")
                }
                if (turn == resignAt) assertEquals(true, generated.resign)
                movesSoFar.add(expected)
            }
            if (resignAt >= 0 && resignAt < expectedMoves.size + 1) {
                val result = answer(AnswerRequest(kind = "move", moves = expectedMoves, komi = komi, level = level, stones = stones, seed = seed))
                if (result is AnswerResult.Move) assertEquals(true, result.result.resign)
            }
        }
        assertEquals(0, totalMismatches, "$totalMismatches divergences sur $totalTurns coups")
        println("Parité vérifiée : $totalTurns coups sur ${games.size} parties, 0 divergence")
    }
    private fun coord(p: Int): String {
        if (p == PASS) return "PASS"
        val x = px(p)
        val y = py(p)
        if (x !in 0 until 9 || y !in 0 until 9) return "?$p"
        return "${"ABCDEFGHJ"[x]}${9 - y}"
    }
}
