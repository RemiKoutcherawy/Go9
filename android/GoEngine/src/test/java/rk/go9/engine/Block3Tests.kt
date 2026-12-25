package rk.go9.engine
import org.junit.After
import org.junit.Before
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertTrue
class Block3Tests {
    @Before
    fun setUp() {
        setClock { 0.0 }
    }
    @After
    fun tearDown() {
        setClock { System.currentTimeMillis().toDouble() }
    }
    @Test
    fun genmovePlaysLegalMove() {
        val b = Board()
        seq(b, listOf(4 to 4, 2 to 2))
        val r = genmove(b, GenmoveOptions(komi = 6.5, level = 4, seed = 3, history = linkedSetOf(b.hash)))
        assertTrue(r.move == PASS || wouldBeLegal(b, r.move, b.turn))
        assertEquals(SIZE, r.ownership.size)
        assertTrue(r.chance!! >= 0.0 && r.chance!! <= 1.0)
        assertTrue(r.reason != null)
    }
    @Test
    fun obviousCaptureAtLowestLevel() {
        val b = Board()
        seq(b, listOf(1 to 0, 8 to 8, 4 to 4, 0 to 0))
        val r = genmove(b, GenmoveOptions(komi = 0.5, level = 0, playouts = 400, timeMs = 2000.0, seed = 11, history = linkedSetOf(b.hash)))
        assertEquals(pt(0, 1), r.move)
    }
    @Test
    fun passAfterPassWhenNothingUseful() {
        val b = Board()
        for (y in 0 until 9) for (x in 0 until 4) b.c[pt(x, y)] = BLACK
        for (y in 0 until 9) for (x in 5 until 9) b.c[pt(x, y)] = WHITE
        b.turn = BLACK
        b.moves = 40
        assertTrue(play(b, PASS))
        val r = genmove(b, GenmoveOptions(komi = 0.5, level = 4, playouts = 200, timeMs = 1500.0, seed = 9, history = linkedSetOf(b.hash)))
        assertEquals(PASS, r.move)
    }
    @Test
    fun resignWhenTooFarBehind() {
        val open = Board()
        placeHandicap(open, 5)
        val early = genmove(open, GenmoveOptions(komi = 0.5, level = 0, playouts = 80, timeMs = 800.0, seed = 2, history = linkedSetOf(open.hash)))
        assertTrue(early.resign != true)
        val b = Board()
        for (y in 0 until 9) b.c[pt(4, y)] = BLACK
        for (y in 3 until 6) {
            b.c[pt(7, y)] = WHITE
            b.c[pt(8, y)] = WHITE
        }
        b.turn = WHITE
        b.moves = 30
        val r = genmove(b, GenmoveOptions(komi = 0.5, level = 0, playouts = 250, timeMs = 1500.0, seed = 5, history = linkedSetOf(b.hash)))
        assertTrue(r.resign == true)
        val hint = genmove(b, GenmoveOptions(komi = 0.5, level = 0, playouts = 250, timeMs = 1500.0, seed = 5, history = linkedSetOf(b.hash), resign = false))
        assertTrue(hint.resign != true)
    }
    @Test
    fun deadStonesRemovedAfterTwoPasses() {
        for (turn in listOf(BLACK, WHITE)) {
            val b = place(column("E") + listOf("B8", "B6", "B4", "B2"), column("F") + listOf("C7", "C3"), turn)
            b.moves = 40
            b.passes = 2
            val ownership = estimateOwnership(b, SearchOptions(komi = 6.5, playouts = 1500, timeMs = 20000.0, seed = 3))
            val dead = deadStones(b, ownership)
            assertEquals(listOf(at("C7"), at("C3")).sorted(), dead.sorted())
            assertEquals(0.5, territoryScore(b, dead, 6.5).margin)
            assertEquals(2, b.passes)
        }
    }
    @Test
    fun captureAfterPassTargetsRightLiberty() {
        val b = place(listOf("B8", "A7", "B6", "D7", "E7"), listOf("B7", "H2"), WHITE)
        assertTrue(play(b, PASS))
        val r = genmove(b, GenmoveOptions(komi = 6.5, level = 5, playouts = 200, timeMs = 20000.0, seed = 3))
        assertEquals(at("C7"), r.move)
    }
    @Test
    fun earlyPassDoesNotMakeComputerPass() {
        for (stones in listOf(0, 5)) {
            for (seed in listOf(1, 2, 3)) {
                val b = Board()
                placeHandicap(b, stones)
                if (stones > 0) assertTrue(play(b, at("C5")))
                assertTrue(play(b, PASS))
                val r = genmove(b, GenmoveOptions(komi = if (stones > 0) 0.5 else 6.5, level = 0, playouts = 400, timeMs = 20000.0, seed = seed))
                assertNotEquals(PASS, r.move)
            }
        }
    }
    @Test
    fun noResignWhenSearchSaysWinnable() {
        val rows = listOf("OX.......", ".X.......", "XX.......", "OXXXXXX..", "OOOOOXX..", "...OXXXO.", "...OXXXO.", "...OOX.O.", ".....OO..")
        val b = Board()
        for ((y, row) in rows.withIndex()) {
            for ((x, ch) in row.withIndex()) if (ch != '.') b.c[pt(x, y)] = if (ch == 'X') BLACK else WHITE
        }
        b.moves = 40
        val r = genmove(b, GenmoveOptions(komi = 6.5, level = 5, playouts = 1500, timeMs = 20000.0, seed = 3))
        assertTrue(r.resign != true)
    }
    @Test
    fun deadStoneNotCapturedInsteadOfBigMove() {
        val b = place(listOf("B9", "B8", "A8", "C8", "D8", "D7", "D6", "C5", "D4", "B4"), listOf("C9", "F8", "F7", "F6", "F4", "G5", "F3", "D2"), BLACK)
        b.c[at("D9")] = 0
        b.moves = 24
        val r = genmove(b, GenmoveOptions(komi = 6.5, level = 7, playouts = 3000, timeMs = 20000.0, seed = 3))
        assertNotEquals(at("D9"), r.move)
    }
    @Test
    fun deadStoneNotCapturedAfterPass() {
        val b = place(column("E") + listOf("B9", "A8", "B7", "C7", "D8"), column("F") + listOf("B8"), WHITE)
        b.moves = 40
        assertTrue(play(b, PASS))
        val r = genmove(b, GenmoveOptions(komi = 6.5, level = 5, playouts = 2000, timeMs = 20000.0, seed = 3))
        assertEquals(PASS, r.move)
    }
}
