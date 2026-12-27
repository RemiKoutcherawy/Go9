package rk.go9
import android.annotation.SuppressLint
import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import rk.go9.engine.BLACK
import rk.go9.engine.FORCES
import rk.go9.engine.LEVEL_CEIL
import rk.go9.engine.LEVEL_FLOOR
import rk.go9.engine.LEVEL_START
object Persistence {
    const val KEY = "go9.v3"
    const val OLD_KEY = "go9.v2"
    private const val STORE = "Go9"
    private fun preferences(context: Context) = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
    private fun stringOrNull(json: JSONObject, key: String): String? = if (json.has(key) && !json.isNull(key)) json.getString(key) else null
    private fun intOrNull(json: JSONObject, key: String): Int? = if (json.has(key) && !json.isNull(key)) json.optInt(key) else null
    private fun readStats(value: JSONArray?): MutableList<GameStat> {
        val result = mutableListOf<GameStat>()
        if (value == null) return result
        for (i in 0 until value.length()) {
            val item = value.optJSONObject(i) ?: continue
            result.add(GameStat(item.optBoolean("won", false), item.optBoolean("tie", false), item.optInt("kyu", 0), item.optInt("strength", 0)))
        }
        return result
    }
    private fun readGame(value: JSONObject?): GameState? {
        if (value == null) return null
        val moves = value.optJSONArray("moves") ?: return null
        val game = GameState()
        for (i in 0 until moves.length()) game.moves.add(moves.optInt(i))
        game.human = value.optInt("human", BLACK)
        game.komi = value.optDouble("komi", 6.5)
        game.stones = value.optInt("stones", 0)
        game.strength = value.optInt("strength", FORCES[0].strength)
        game.over = value.optBoolean("over", false)
        game.result = value.optString("result", "")
        game.hint = value.optInt("hint", 0)
        game.resume = value.optInt("resume", 0)
        game.levelAtStart = intOrNull(value, "levelAtStart")
        game.resultLine = stringOrNull(value, "resultLine")
        game.scoring = null
        game.marks = null
        return game
    }
    private fun gameJson(game: GameState): JSONObject {
        val moves = JSONArray()
        for (move in game.moves) moves.put(move)
        return JSONObject()
            .put("moves", moves)
            .put("human", game.human)
            .put("komi", game.komi)
            .put("stones", game.stones)
            .put("strength", game.strength)
            .put("over", game.over)
            .put("result", game.result)
            .put("hint", game.hint)
            .put("resume", game.resume)
            .put("levelAtStart", game.levelAtStart ?: JSONObject.NULL)
            .put("resultLine", game.resultLine ?: JSONObject.NULL)
            .put("scoring", JSONObject.NULL)
            .put("marks", JSONObject.NULL)
    }
    private fun statsJson(stats: List<GameStat>): JSONArray {
        val result = JSONArray()
        for (stat in stats) result.put(JSONObject().put("won", stat.won).put("tie", stat.tie).put("kyu", stat.kyu).put("strength", stat.strength))
        return result
    }
    @SuppressLint("ApplySharedPref")
    fun saveState(context: Context, prefs: GamePrefs, game: GameState) {
        val root = JSONObject()
            .put("level", prefs.level)
            .put("force", prefs.force)
            .put("language", prefs.language.code)
            .put("game", gameJson(game))
            .put("showScore", prefs.showScore)
            .put("showDead", prefs.showDead)
            .put("stats", statsJson(prefs.stats))
        preferences(context).edit().putString(KEY, root.toString()).commit()
    }
    fun loadPrefs(context: Context): GamePrefs {
        val store = preferences(context)
        val current = store.getString(KEY, null)
        if (current != null) {
            try {
                val root = JSONObject(current)
                val prefs = GamePrefs()
                prefs.level = maxOf(LEVEL_FLOOR, minOf(LEVEL_CEIL, root.optInt("level", LEVEL_START)))
                val force = root.optInt("force", 0)
                prefs.force = if (force in FORCES.indices) force else 0
                prefs.language = if (root.optString("language", "fr") == "en") Language.ENGLISH else Language.FRENCH
                prefs.showScore = root.optBoolean("showScore", false)
                prefs.showDead = root.optBoolean("showDead", false)
                prefs.stats = readStats(root.optJSONArray("stats"))
                prefs.game = readGame(root.optJSONObject("game"))
                return prefs
            } catch (_: Exception) {
                // Sauvegarde illisible : on essaie l'ancien format, puis les valeurs par défaut.
            }
        }
        val old = store.getString(OLD_KEY, null)
        if (old != null) {
            try {
                val root = JSONObject(old)
                return GamePrefs(showScore = root.optBoolean("showScore", false), showDead = root.optBoolean("showDead", false), stats = readStats(root.optJSONArray("stats")))
            } catch (_: Exception) {
                // Ancienne sauvegarde illisible : valeurs par défaut.
            }
        }
        return GamePrefs()
    }
}
