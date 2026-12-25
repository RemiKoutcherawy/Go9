package rk.go9
import rk.go9.engine.BLACK
import rk.go9.engine.FORCES
import rk.go9.engine.LEVEL_START
import rk.go9.engine.TerritoryResult
import rk.go9.engine.WHITE
data class ScoringInfo(val dead: Set<Int>, val score: TerritoryResult)
data class GameStat(val won: Boolean, val tie: Boolean, val kyu: Int = 0, val strength: Int = 0)
data class GameState(
    var moves: MutableList<Int> = mutableListOf(),
    var human: Int = BLACK,
    var komi: Double = 6.5,
    var stones: Int = 0,
    var strength: Int = FORCES[0].strength,
    var over: Boolean = false,
    var result: String = "",
    var hint: Int = 0,
    var resume: Int = 0,
    var levelAtStart: Int? = null,
    var resultLine: String? = null,
    var scoring: ScoringInfo? = null,
    var marks: ScoringInfo? = null
) {
    fun mover(i: Int): Int {
        val first = if (stones >= 2) WHITE else BLACK
        return if (i % 2 == 0) first else 3 - first
    }
}
data class GamePrefs(
    var level: Int = LEVEL_START,
    var force: Int = 0,
    var language: Language = Language.FRENCH,
    var showScore: Boolean = false,
    var showDead: Boolean = false,
    var stats: MutableList<GameStat> = mutableListOf(),
    var game: GameState? = null
)
