package rk.go9
import org.json.JSONArray
import org.json.JSONObject
import rk.go9.engine.AnswerRequest
import rk.go9.engine.AnswerResult
import rk.go9.engine.GenmoveResult
fun AnswerRequest.toJson(): JSONObject {
    val movesJson = JSONArray()
    for (move in moves) movesJson.put(move)
    return JSONObject()
        .put("id", id)
        .put("kind", kind)
        .put("moves", movesJson)
        .put("komi", komi ?: JSONObject.NULL)
        .put("level", level ?: JSONObject.NULL)
        .put("stones", stones ?: JSONObject.NULL)
        .put("seed", seed ?: JSONObject.NULL)
}
fun EngineResponse.toJson(): JSONObject {
    val root = JSONObject().put("id", id)
    when (val answer = result) {
        is AnswerResult.Analyse -> root.put("ownership", answer.ownership.jsonArray())
        is AnswerResult.Move -> root.put("ownership", answer.result.ownership.jsonArray()).putGenmove(answer.result)
    }
    return root
}
private fun JSONObject.putGenmove(result: GenmoveResult): JSONObject = apply {
    put("playouts", result.playouts)
    put("ms", result.ms)
    put("winrate", result.winrate)
    put("move", result.move)
    if (result.chance != null) put("chance", result.chance)
    if (result.reason != null) put("reason", result.reason)
    if (result.resign != null) put("resign", result.resign)
}
private fun FloatArray.jsonArray(): JSONArray {
    val result = JSONArray()
    for (value in this) result.put(value.toDouble())
    return result
}
