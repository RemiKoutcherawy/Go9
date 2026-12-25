package rk.go9.engine
data class Force(val label: String, val strength: Int)
val FORCES = listOf(Force("Facile", 1), Force("Moyen", 3), Force("Fort", 7))
const val FORCE_START = 1
const val LEVEL_FLOOR = 0
const val LEVEL_START = 0
const val LEVEL_CEIL = 9
data class LevelSetup(val level: Int, val kyu: Int, val human: Int, val stones: Int, val komi: Double, val label: String)
fun levelSetup(level: Int): LevelSetup {
    val lv = maxOf(LEVEL_FLOOR, minOf(LEVEL_CEIL, level))
    val kyu = 12 - lv
    val human = if (lv <= 4) BLACK else WHITE
    val stones = if (lv <= 4) 4 - lv else lv - 5
    val handicap = if (stones != 0) " · $stones pierre${if (stones > 1) "s" else ""} de handicap" else ""
    return LevelSetup(lv, kyu, human, stones, if (stones != 0) 0.5 else 6.5, "$kyu kyu · vous jouez ${if (human == BLACK) "Noir" else "Blanc"}$handicap")
}
data class AnswerRequest(
    val kind: String,
    val moves: List<Int>,
    val komi: Double? = null,
    val level: Int? = null,
    val stones: Int? = null,
    val seed: Int? = null,
    val id: Int = 0,
    val cancel: CancelToken? = null
)
sealed class AnswerResult {
    data class Analyse(val ownership: FloatArray) : AnswerResult()
    data class Move(val result: GenmoveResult) : AnswerResult()
}
fun answer(req: AnswerRequest, quick: Boolean = false): AnswerResult {
    val replayed = replay(req.moves, req.stones ?: 0)
    val b = replayed.b
    val history = replayed.history
    if (b.passes >= 2) b.passes = 1
    if (req.kind == "analyse") {
        val ownership = estimateOwnership(b, SearchOptions(
            komi = req.komi ?: 0.0,
            playouts = if (quick) 1500 else 4000,
            timeMs = if (quick) 2000.0 else 4000.0,
            seed = req.seed ?: 12345,
            history = history,
            cancel = req.cancel
        ))
        return AnswerResult.Analyse(ownership)
    }
    if (req.kind == "hint") {
        return AnswerResult.Move(genmove(b, GenmoveOptions(
            komi = req.komi,
            playouts = if (quick) 4000 else 20000,
            timeMs = if (quick) 2500.0 else 4000.0,
            seed = req.seed,
            history = history,
            resign = false,
            cancel = req.cancel
        )))
    }
    return AnswerResult.Move(genmove(b, GenmoveOptions(
        komi = req.komi,
        level = req.level,
        timeMs = if (quick) 700.0 else MOVE_TIME,
        seed = req.seed,
        history = history,
        cancel = req.cancel
    )))
}
