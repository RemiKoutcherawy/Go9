package rk.go9.engine
import kotlin.test.assertTrue
internal fun seq(b: Board, ms: List<Pair<Int, Int>>) {
    for (m in ms) assertTrue(play(b, pt(m.first, m.second)), "coup illégal $m")
}
internal fun mk(bl: List<Pair<Int, Int>>, wh: List<Pair<Int, Int>>, turn: Int): Board {
    val b = Board()
    for ((x, y) in bl) b.c[pt(x, y)] = BLACK
    for ((x, y) in wh) b.c[pt(x, y)] = WHITE
    b.turn = turn
    b.moves = 10
    return b
}
internal fun at(s: String): Int {
    val x = "ABCDEFGHJ".indexOf(s[0])
    val y = 9 - s.substring(1).toInt()
    return pt(x, y)
}
internal fun place(bl: List<String>, wh: List<String>, turn: Int): Board {
    fun xy(s: String): Pair<Int, Int> {
        val p = at(s)
        return px(p) to py(p)
    }
    return mk(bl.map(::xy), wh.map(::xy), turn)
}
internal fun column(c: String) = (1..9).map { "$c$it" }
internal data class JsonNumber(val text: String)
internal class JsonParser(private val text: String) {
    private var index = 0
    fun parse(): Any? {
        val value = value()
        whitespace()
        check(index == text.length)
        return value
    }
    private fun whitespace() {
        while (index < text.length && text[index].isWhitespace()) index++
    }
    private fun value(): Any? {
        whitespace()
        return when (text[index]) {
            '{' -> objectValue()
            '[' -> arrayValue()
            '"' -> stringValue()
            't' -> literal("true", true)
            'f' -> literal("false", false)
            'n' -> literal("null", null)
            else -> numberValue()
        }
    }
    private fun literal(word: String, result: Any?): Any? {
        check(text.regionMatches(index, word, 0, word.length))
        index += word.length
        return result
    }
    private fun objectValue(): Map<String, Any?> {
        index++
        val result = linkedMapOf<String, Any?>()
        whitespace()
        if (text[index] == '}') {
            index++
            return result
        }
        while (true) {
            whitespace()
            val key = stringValue()
            whitespace()
            check(text[index++] == ':')
            result[key] = value()
            whitespace()
            val delimiter = text[index++]
            if (delimiter == '}') return result
            check(delimiter == ',')
        }
    }
    private fun arrayValue(): List<Any?> {
        index++
        val result = mutableListOf<Any?>()
        whitespace()
        if (text[index] == ']') {
            index++
            return result
        }
        while (true) {
            result.add(value())
            whitespace()
            val delimiter = text[index++]
            if (delimiter == ']') return result
            check(delimiter == ',')
        }
    }
    private fun stringValue(): String {
        check(text[index++] == '"')
        val result = StringBuilder()
        while (true) {
            val ch = text[index++]
            if (ch == '"') return result.toString()
            if (ch != '\\') {
                result.append(ch)
                continue
            }
            when (val escaped = text[index++]) {
                '"', '\\', '/' -> result.append(escaped)
                'b' -> result.append('\b')
                'f' -> result.append('\u000c')
                'n' -> result.append('\n')
                'r' -> result.append('\r')
                't' -> result.append('\t')
                'u' -> {
                    result.append(text.substring(index, index + 4).toInt(16).toChar())
                    index += 4
                }
                else -> error("escape $escaped")
            }
        }
    }
    private fun numberValue(): JsonNumber {
        val start = index
        while (index < text.length && text[index] in "+-0123456789.eE") index++
        return JsonNumber(text.substring(start, index))
    }
}
@Suppress("UNCHECKED_CAST")
internal fun Any?.obj() = this as Map<String, Any?>
@Suppress("UNCHECKED_CAST")
internal fun Any?.arr() = this as List<Any?>
internal fun Any?.str() = this as String
internal fun Any?.int() = (this as JsonNumber).text.toInt()
internal fun Any?.long() = (this as JsonNumber).text.toLong()
internal fun Any?.double() = (this as JsonNumber).text.toDouble()
internal fun Any?.bool() = this as Boolean
internal fun resource(name: String): String = requireNotNull(Thread.currentThread().contextClassLoader.getResource(name)).readText()
