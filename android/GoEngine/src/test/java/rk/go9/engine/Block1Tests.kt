package rk.go9.engine
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
class Block1Tests {
    @Test
    fun captureAndSuicide() {
        val b = Board()
        seq(b, listOf(1 to 0, 0 to 0, 0 to 1))
        assertEquals(0, b.c[pt(0, 0)])
        assertEquals(1, b.caps[BLACK])
        assertFalse(play(b, pt(0, 0)))
    }
    @Test
    fun ko() {
        val b = Board()
        seq(b, listOf(1 to 0, 2 to 0, 0 to 1, 3 to 1, 1 to 2, 2 to 2, 5 to 5, 1 to 1, 2 to 1))
        assertEquals(0, b.c[pt(1, 1)])
        assertFalse(play(b, pt(1, 1)))
        seq(b, listOf(7 to 7, 6 to 6))
        assertTrue(play(b, pt(1, 1)))
    }
    @Test
    fun placeHandicap() {
        val b = Board()
        placeHandicap(b, 5)
        assertEquals(WHITE, b.turn)
        assertEquals(BLACK, b.c[pt(4, 4)])
        assertEquals(0, b.moves)
    }
    @Test
    fun zobristParity() {
        val reference = JsonParser(resource("zob_reference.json")).parse().arr()
        assertEquals(reference.size, ZOB.size)
        for (i in ZOB.indices) assertEquals(reference[i].int(), ZOB[i], "ZOB[$i]")
    }
    @Test
    fun rngParity() {
        val reference = JsonParser(resource("rng_reference.json")).parse().obj()
        val seeds = reference.getValue("seeds").arr()
        val sequences = reference.getValue("sequences").arr()
        for (index in seeds.indices) {
            val rng = makeRng(seeds[index].long())
            val expected = sequences[index].arr()
            for (i in expected.indices) assertEquals(expected[i].double(), rng(), 1e-15, "RNG seed=${seeds[index].long()} appel #$i")
        }
    }
    @Test
    fun pointConversion() {
        assertEquals(12, pt(0, 0))
        assertEquals(60, pt(4, 4))
        assertEquals(108, pt(8, 8))
        assertEquals(0, px(pt(0, 0)))
        assertEquals(0, py(pt(0, 0)))
        assertEquals(4, px(pt(4, 4)))
        assertEquals(4, py(pt(4, 4)))
        assertEquals(8, px(pt(8, 8)))
        assertEquals(8, py(pt(8, 8)))
        for (p in POINTS) assertEquals(p, pt(px(p), py(p)))
    }
    @Test
    fun wouldBeLegalAndIsEyeish() {
        val b = Board()
        assertTrue(wouldBeLegal(b, pt(4, 4), BLACK))
        assertTrue(play(b, pt(4, 4)))
        assertFalse(wouldBeLegal(b, pt(4, 4), WHITE))
        val b2 = Board()
        for ((x, y) in listOf(3 to 4, 5 to 4, 4 to 3, 4 to 5)) b2.c[pt(x, y)] = BLACK
        assertTrue(isEyeish(b2, pt(4, 4), BLACK))
        assertFalse(isEyeish(b2, pt(4, 4), WHITE))
    }
}
