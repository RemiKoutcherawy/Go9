package rk.go9.engine
import org.junit.After
import org.junit.Before
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
class Block4Tests {
    @Before
    fun setUp() {
        setClock { 0.0 }
    }
    @After
    fun tearDown() {
        setClock { System.currentTimeMillis().toDouble() }
    }
    @Test
    fun levelSetup() {
        val path = listOf(
            Triple(12, BLACK, 4), Triple(11, BLACK, 3), Triple(10, BLACK, 2), Triple(9, BLACK, 1), Triple(8, BLACK, 0),
            Triple(7, WHITE, 0), Triple(6, WHITE, 1), Triple(5, WHITE, 2), Triple(4, WHITE, 3), Triple(3, WHITE, 4)
        )
        assertEquals(path.size, LEVEL_CEIL - LEVEL_FLOOR + 1)
        for ((i, e) in path.withIndex()) {
            val s = levelSetup(i)
            assertEquals(i, s.level)
            assertEquals(e.first, s.kyu)
            assertEquals(e.second, s.human)
            assertEquals(e.third, s.stones)
            assertEquals(if (e.third > 0) 0.5 else 6.5, s.komi)
            assertEquals(if (e.third >= 2) WHITE else BLACK, replay(emptyList(), e.third).b.turn)
        }
        assertEquals(12, levelSetup(LEVEL_START).kyu)
        assertEquals("12 kyu · vous jouez Noir · 4 pierres de handicap", levelSetup(0).label)
        assertEquals("7 kyu · vous jouez Blanc", levelSetup(5).label)
        assertEquals("6 kyu · vous jouez Blanc · 1 pierre de handicap", levelSetup(6).label)
        assertEquals(LEVEL_CEIL, levelSetup(99).level)
        assertEquals(LEVEL_FLOOR, levelSetup(-1).level)
        for (f in FORCES) assertTrue(STRENGTHS.indices.contains(f.strength), f.label)
        for (i in 1 until STRENGTHS.size) assertTrue(STRENGTHS[i].playouts > STRENGTHS[i - 1].playouts)
    }
    @Test
    fun answerAnalyse() {
        val result = answer(AnswerRequest(kind = "analyse", moves = listOf(pt(4, 4), pt(2, 2)), komi = 6.5, seed = 3), quick = true)
        assertTrue(result is AnswerResult.Analyse)
        assertEquals(SIZE, (result as AnswerResult.Analyse).ownership.size)
    }
    @Test
    fun answerHint() {
        val result = answer(AnswerRequest(kind = "hint", moves = listOf(pt(4, 4), pt(2, 2)), komi = 6.5, seed = 3), quick = true)
        assertTrue(result is AnswerResult.Move)
        val move = (result as AnswerResult.Move).result
        assertTrue(move.resign != true)
        assertEquals(SIZE, move.ownership.size)
    }
    @Test
    fun answerNormalMove() {
        val req = AnswerRequest(kind = "move", moves = listOf(pt(4, 4), pt(2, 2)), komi = 6.5, level = 4, seed = 3)
        val result = answer(req, quick = true)
        assertTrue(result is AnswerResult.Move)
        val move = (result as AnswerResult.Move).result
        val b = replay(req.moves, 0).b
        assertTrue(move.move == PASS || wouldBeLegal(b, move.move, b.turn))
    }
    @Test
    fun answerWithHandicap() {
        val req = AnswerRequest(kind = "move", moves = emptyList(), komi = 0.5, level = 0, stones = 5, seed = 1)
        val result = answer(req, quick = true)
        assertTrue(result is AnswerResult.Move)
        val move = (result as AnswerResult.Move).result
        val b = replay(emptyList(), 5).b
        assertEquals(WHITE, b.turn)
        assertTrue(move.move == PASS || wouldBeLegal(b, move.move, b.turn))
    }
}
