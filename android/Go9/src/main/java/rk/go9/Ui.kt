package rk.go9
import android.content.Context
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
internal val inkColor = Color.rgb(0xf1, 0xec, 0xe2)
internal val muteColor = Color.rgb(0xb7, 0xc2, 0xc0)
internal val lineColor = Color.rgb(0x2e, 0x49, 0x52)
internal val redColor = Color.rgb(0xe4, 0x57, 0x2e)
internal val backgroundColor = Color.rgb(0x14, 0x23, 0x2a)
internal val background2Color = Color.rgb(0x1c, 0x31, 0x39)
internal val dialogColor = Color.rgb(0x1f, 0x34, 0x3c)
internal fun Context.dp(value: Int) = (value * resources.displayMetrics.density).toInt()
internal fun Context.dpFloat(value: Float) = value * resources.displayMetrics.density
internal fun textView(context: Context, text: String, size: Float = 16f, color: Int = inkColor, bold: Boolean = false): TextView = TextView(context).apply {
    this.text = text
    setTextColor(color)
    setTextSize(TypedValue.COMPLEX_UNIT_SP, size)
    if (bold) setTypeface(typeface, android.graphics.Typeface.BOLD)
}
internal fun buttonView(context: Context, text: String, main: Boolean = false): Button = Button(context).apply {
    this.text = text
    isAllCaps = false
    gravity = Gravity.CENTER
    maxLines = 1
    minHeight = context.dp(44)
    setPadding(context.dp(8), 0, context.dp(8), 0)
    setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
    setAutoSizeTextTypeUniformWithConfiguration(10, 16, 1, TypedValue.COMPLEX_UNIT_SP)
    setTextColor(if (main) Color.WHITE else inkColor)
    background = GradientDrawable().apply {
        setColor(if (main) redColor else background2Color)
        cornerRadius = context.dpFloat(8f)
        setStroke(context.dp(1), if (main) redColor else lineColor)
    }
}
internal fun rowView(context: Context): LinearLayout = LinearLayout(context).apply {
    orientation = LinearLayout.HORIZONTAL
    gravity = Gravity.CENTER_VERTICAL
    minimumHeight = context.dp(48)
}
internal fun spacerView(context: Context, height: Int = 8): View = View(context).apply {
    layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, context.dp(height))
}
