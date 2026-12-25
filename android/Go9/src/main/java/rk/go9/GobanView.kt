package rk.go9
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.DashPathEffect
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.util.AttributeSet
import android.view.MotionEvent
import android.view.View
import kotlin.math.min
import kotlin.math.round
import kotlin.math.sin
import rk.go9.engine.BLACK
import rk.go9.engine.Board
import rk.go9.engine.EMPTY
import rk.go9.engine.POINTS
import rk.go9.engine.WHITE
import rk.go9.engine.makeRng
import rk.go9.engine.pt
import rk.go9.engine.px
import rk.go9.engine.py
class GobanView @JvmOverloads constructor(context: Context, attrs: AttributeSet? = null) : View(context, attrs) {
    private val margin = 40f
    private val step = 55f
    private val boardSize = 520f
    private val stoneRadius = 25.5f
    private val woodRect = RectF(0f, 0f, boardSize, boardSize)
    private val shadowRect = RectF()
    private val territoryRect = RectF()
    private val hoshiPoints = listOf(2 to 2, 6 to 2, 4 to 4, 2 to 6, 6 to 6)
    private val stoneColors = intArrayOf(BLACK, WHITE)
    private val blackStoneShader = RadialGradient(-stoneRadius * 0.3f, -stoneRadius * 0.4f, stoneRadius * 1.2f, intArrayOf(Color.rgb(0x70, 0x70, 0x70), Color.rgb(0x26, 0x26, 0x26), Color.rgb(0x05, 0x05, 0x05)), floatArrayOf(0f, 0.5f, 1f), Shader.TileMode.CLAMP)
    private val whiteStoneShader = RadialGradient(-stoneRadius * 0.3f, -stoneRadius * 0.4f, stoneRadius * 1.2f, intArrayOf(Color.WHITE, Color.rgb(0xec, 0xe7, 0xdc), Color.rgb(0xb9, 0xb2, 0xa3)), floatArrayOf(0f, 0.6f, 1f), Shader.TileMode.CLAMP)
    private val woodLight = Color.rgb(0xe2, 0xb5, 0x65)
    private val woodDark = Color.rgb(0xc5, 0x8e, 0x3e)
    private val lineColor = Color.rgb(0x3d, 0x2a, 0x14)
    private val accentRed = Color.rgb(0xe4, 0x57, 0x2e)
    private val grainColor = Color.rgb(0x7a, 0x4a, 0x17)
    private val woodPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = LinearGradient(0f, 0f, boardSize, boardSize, intArrayOf(woodLight, woodDark), floatArrayOf(0f, 1f), Shader.TileMode.CLAMP)
    }
    private val gridPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = lineColor
        style = Paint.Style.STROKE
    }
    private val hoshiPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = lineColor }
    private val grainPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = grainColor
        style = Paint.Style.STROKE
    }
    private val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.BLACK }
    private val stonePaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val markerPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = accentRed
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
    }
    private val territoryPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
    }
    private val territoryStrokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = lineColor
        style = Paint.Style.STROKE
        strokeWidth = 1f
    }
    private data class Grain(val path: Path, val opacity: Float, val width: Float)
    private val grains = buildGrain()
    var board: Board? = null
    var scoring: ScoringInfo? = null
    var marks: ScoringInfo? = null
    var showScore = false
    var showDead = false
    var hint = 0
    var over = false
    var onTap: ((Int) -> Unit)? = null
    init {
        isClickable = true
        isFocusable = true
        contentDescription = "Goban 9×9"
    }
    private fun buildGrain(): List<Grain> {
        val rng = makeRng(42)
        val result = mutableListOf<Grain>()
        for (i in 0 until 26) {
            val y = rng() * 520.0
            val amplitude = 6.0 + rng() * 14.0
            val frequency = 0.006 + rng() * 0.01
            val phase = rng() * 6.0
            val opacity = 0.06 + rng() * 0.1
            val width = 1.0 + rng() * 3.0
            val path = Path()
            path.moveTo(0f, y.toFloat())
            var x = 20
            while (x <= 520) {
                val yy = y + amplitude * sin(x * frequency + phase)
                path.lineTo(x.toFloat(), yy.toFloat())
                x += 20
            }
            result.add(Grain(path, opacity.toFloat(), width.toFloat()))
        }
        return result
    }
    private fun geometry(): Triple<Float, Float, Float> {
        val scale = min(width, height) / boardSize
        return Triple(scale, (width - boardSize * scale) / 2f, (height - boardSize * scale) / 2f)
    }
    private fun pointAt(x: Float, y: Float): Int {
        val (scale, offsetX, offsetY) = geometry()
        if (scale <= 0f) return 0
        val gx = round(((x - offsetX) / scale - margin) / step).toInt()
        val gy = round(((y - offsetY) / scale - margin) / step).toInt()
        return if (gx in 0 until 9 && gy in 0 until 9) pt(gx, gy) else 0
    }
    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_UP) {
            val p = pointAt(event.x, event.y)
            if (p != 0) {
                performClick()
                onTap?.invoke(p)
            }
        }
        return true
    }
    override fun performClick(): Boolean {
        super.performClick()
        return true
    }
    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val current = board ?: return
        val (scale, offsetX, offsetY) = geometry()
        if (scale <= 0f) return
        canvas.save()
        canvas.translate(offsetX, offsetY)
        canvas.scale(scale, scale)
        canvas.drawRoundRect(woodRect, 8f, 8f, woodPaint)
        drawGrain(canvas)
        drawGrid(canvas)
        drawHoshi(canvas)
        val sc = scoring ?: marks
        val review = scoring != null && !over
        val showDeadMark = review || showDead
        val showScoreMark = review || showScore
        drawStones(canvas, current, sc, showDeadMark)
        if (showScoreMark && sc != null) {
            drawSeki(canvas, sc)
            drawTerritory(canvas, sc)
        }
        drawLastMove(canvas, current)
        if (hint != 0) drawHint(canvas, hint)
        canvas.restore()
    }
    private fun drawGrain(canvas: Canvas) {
        for (grain in grains) {
            grainPaint.alpha = (grain.opacity * 255).toInt()
            grainPaint.strokeWidth = grain.width
            canvas.drawPath(grain.path, grainPaint)
        }
        grainPaint.alpha = 255
    }
    private fun drawGrid(canvas: Canvas) {
        for (i in 0 until 9) {
            val a = margin + i * step
            gridPaint.strokeWidth = if (i % 8 == 0) 2f else 1.2f
            canvas.drawLine(margin, a, margin + 8 * step, a, gridPaint)
            canvas.drawLine(a, margin, a, margin + 8 * step, gridPaint)
        }
    }
    private fun drawHoshi(canvas: Canvas) {
        for ((x, y) in hoshiPoints) {
            canvas.drawCircle(margin + x * step, margin + y * step, 4f, hoshiPaint)
        }
    }
    private fun drawStones(canvas: Canvas, b: Board, sc: ScoringInfo?, showDeadMark: Boolean) {
        for (p in POINTS) {
            val value = b.c[p]
            if (value != BLACK && value != WHITE) continue
            val x = margin + px(p) * step
            val y = margin + py(p) * step
            val dead = showDeadMark && sc?.dead?.contains(p) == true
            val alpha = if (dead) 0.45f else 1f
            shadowPaint.alpha = (255 * alpha * 0.3f).toInt()
            shadowRect.set(x + 3f - 25f, y + 4f - 24f, x + 3f + 25f, y + 4f + 24f)
            canvas.drawOval(shadowRect, shadowPaint)
            canvas.save()
            canvas.translate(x, y)
            stonePaint.shader = if (value == BLACK) blackStoneShader else whiteStoneShader
            stonePaint.alpha = (255 * alpha).toInt()
            canvas.drawCircle(0f, 0f, stoneRadius, stonePaint)
            canvas.restore()
            stonePaint.shader = null
            if (dead) {
                markerPaint.alpha = 255
                markerPaint.strokeWidth = 4f
                markerPaint.pathEffect = null
                canvas.drawLine(x - 10f, y - 10f, x + 10f, y + 10f, markerPaint)
                canvas.drawLine(x + 10f, y - 10f, x - 10f, y + 10f, markerPaint)
            }
        }
        shadowPaint.alpha = 255
        stonePaint.alpha = 255
    }
    private fun drawSeki(canvas: Canvas, sc: ScoringInfo) {
        markerPaint.alpha = 255
        markerPaint.strokeWidth = 2.5f
        markerPaint.pathEffect = null
        for (p in sc.score.seki) {
            val x = margin + px(p) * step
            val y = margin + py(p) * step
            canvas.drawCircle(x, y, 6f, markerPaint)
        }
    }
    private fun drawTerritory(canvas: Canvas, sc: ScoringInfo) {
        for (col in stoneColors) {
            territoryPaint.color = if (col == BLACK) Color.rgb(0x11, 0x11, 0x11) else Color.WHITE
            for (p in sc.score.territory[col].orEmpty()) {
                val x = margin + px(p) * step
                val y = margin + py(p) * step
                territoryRect.set(x - 9f, y - 9f, x + 9f, y + 9f)
                canvas.drawRoundRect(territoryRect, 2f, 2f, territoryPaint)
                canvas.drawRoundRect(territoryRect, 2f, 2f, territoryStrokePaint)
            }
        }
    }
    private fun drawLastMove(canvas: Canvas, b: Board) {
        if (b.last <= 0 || b.c[b.last] == EMPTY) return
        val x = margin + px(b.last) * step
        val y = margin + py(b.last) * step
        markerPaint.alpha = 255
        markerPaint.style = Paint.Style.FILL
        markerPaint.pathEffect = null
        canvas.drawCircle(x, y, 8f, markerPaint)
        markerPaint.style = Paint.Style.STROKE
    }
    private fun drawHint(canvas: Canvas, p: Int) {
        val x = margin + px(p) * step
        val y = margin + py(p) * step
        markerPaint.alpha = 255
        markerPaint.style = Paint.Style.STROKE
        markerPaint.strokeWidth = 4f
        markerPaint.pathEffect = DashPathEffect(floatArrayOf(6f, 5f), 0f)
        canvas.drawCircle(x, y, 22f, markerPaint)
        markerPaint.pathEffect = null
    }
}
