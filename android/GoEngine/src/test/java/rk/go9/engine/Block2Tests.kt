package rk.go9.engine
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
class Block2Tests {
    @Test
    fun japaneseScore() {
        assertEquals(-6.5, territoryScore(Board(), emptySet(), 6.5).margin)
        val b = Board()
        for (y in 0 until 9) {
            b.c[pt(4, y)] = BLACK
            b.c[pt(5, y)] = WHITE
        }
        val t = territoryScore(b, emptySet(), 0.0)
        assertEquals(36, t.black)
        assertEquals(27.0, t.white)
    }
    @Test
    fun openRegionTerritory() {
        val b = mk(listOf(2 to 4), listOf(6 to 4), BLACK)
        val own = DoubleArray(SIZE)
        for (p in POINTS) own[p] = if (px(p) < 4) 0.8 else if (px(p) > 4) -0.8 else 0.1
        val open = territoryScore(b, emptySet(), 6.5, own)
        assertEquals(35, open.territory.getValue(BLACK).size)
        assertEquals(35, open.territory.getValue(WHITE).size)
        val strict = territoryScore(b, emptySet(), 6.5)
        assertEquals(0, strict.territory.getValue(BLACK).size)
        assertEquals(0, strict.territory.getValue(WHITE).size)
    }
    @Test
    fun seki() {
        val b = mk(
            listOf(1 to 0, 1 to 1, 1 to 2, 1 to 3, 0 to 3),
            listOf(0 to 1, 2 to 0, 2 to 1, 2 to 2, 2 to 3, 2 to 4, 1 to 4, 0 to 4),
            BLACK
        )
        val t = territoryScore(b, emptySet(), 6.5)
        assertEquals(6, t.seki.size)
        assertFalse(t.territory.getValue(BLACK).contains(pt(0, 0)))
        assertFalse(t.territory.getValue(WHITE).contains(pt(0, 0)))
        assertEquals(81 - 13 - 2, t.territory.getValue(WHITE).size)
    }
    @Test
    fun bensonAlive() {
        val wall = Board()
        for (y in 0 until 9) wall.c[pt(4, y)] = BLACK
        assertEquals(0, bensonAlive(wall, BLACK).size)
        val eyes = mk(listOf(1 to 0, 1 to 1, 0 to 2, 1 to 2, 2 to 2, 3 to 2, 3 to 1, 3 to 0), emptyList(), WHITE)
        assertEquals(8, bensonAlive(eyes, BLACK).size)
    }
    @Test
    fun ladders() {
        val t = tactical(mk(listOf(3 to 4, 4 to 3, 5 to 5), listOf(4 to 4), BLACK), pt(4, 4))
        assertEquals("unsettled", t.status)
        assertEquals(pt(5, 4), t.attack)
        val safe = tactical(mk(listOf(3 to 4, 4 to 3, 5 to 5), listOf(4 to 4, 7 to 1, 1 to 7), BLACK), pt(4, 4))
        assertEquals("safe", safe.status)
    }
    @Test
    fun armiesAndEyes() {
        val a = analyze(mk(listOf(1 to 0, 1 to 1, 0 to 2, 1 to 2, 2 to 2, 3 to 2, 3 to 1, 3 to 0), emptyList(), WHITE))
        assertEquals(1, a.armies.size)
        assertEquals(6, a.armies[0].code)
        assertEquals(2.0, a.armies[0].eyes)
        val d = analyze(mk(listOf(2 to 2, 3 to 3, 5 to 2), emptyList(), WHITE))
        assertEquals(d.aid[pt(2, 2)], d.aid[pt(3, 3)])
        assertNotEquals(d.aid[pt(2, 2)], d.aid[pt(5, 2)])
    }
    @Test
    fun suggestedMoves() {
        val s1 = suggest(mk(listOf(1 to 0, 6 to 6), listOf(0 to 0, 4 to 4), BLACK))
        assertEquals("capture", s1.map[pt(0, 1)]?.reason)
        val s2 = suggest(mk(listOf(3 to 4, 4 to 3, 5 to 5), listOf(4 to 4), BLACK))
        assertEquals("ladder", s2.map[pt(5, 4)]?.reason)
        val s3 = suggest(mk(listOf(3 to 4, 4 to 3, 5 to 5), listOf(4 to 4), WHITE))
        assertEquals("save", s3.map[pt(5, 4)]?.reason)
    }
}
