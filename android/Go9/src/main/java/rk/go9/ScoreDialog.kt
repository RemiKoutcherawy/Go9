package rk.go9
import android.app.AlertDialog
import android.content.Context
import android.graphics.drawable.ColorDrawable
import android.view.Gravity
import android.view.View
import android.widget.LinearLayout
import android.widget.ScrollView
import rk.go9.engine.TerritoryResult
class ScoreDialog(
    private val context: Context,
    private val score: TerritoryResult,
    private val komi: Double,
    private val onAccept: () -> Unit,
    private val onDispute: () -> Unit
) {
    fun show(): AlertDialog {
        val content = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(context.dp(20), context.dp(20), context.dp(20), context.dp(20))
        }
        content.addView(textView(context, L10n.score, 22f, inkColor, true))
        addRow(content, "", L10n.black, L10n.white, true, false)
        addRow(content, L10n.territory, score.territory[rk.go9.engine.BLACK].orEmpty().size.toString(), score.territory[rk.go9.engine.WHITE].orEmpty().size.toString(), false, false)
        addRow(content, L10n.prisoners, score.prisoners[rk.go9.engine.BLACK].toString(), score.prisoners[rk.go9.engine.WHITE].toString(), false, false)
        addRow(content, L10n.komi, "0", L10n.fmt(komi), false, false)
        addRow(content, L10n.total, L10n.fmt(score.black.toDouble()), L10n.fmt(score.white), false, true)
        val margin = kotlin.math.abs(score.margin)
        val result = when {
            margin == 0.0 -> L10n.tie
            score.margin > 0 -> L10n.blackWins(margin)
            else -> L10n.whiteWins(margin)
        }
        val resultView = textView(context, result, 16f, inkColor, true)
        resultView.gravity = Gravity.CENTER
        content.addView(resultView)
        val buttons = rowView(context)
        val accept = buttonView(context, L10n.accept, true)
        val dispute = buttonView(context, L10n.dispute)
        buttons.addView(accept, LinearLayout.LayoutParams(0, context.dp(48), 1f))
        buttons.addView(dispute, LinearLayout.LayoutParams(0, context.dp(48), 1f))
        content.addView(buttons)
        val scroll = ScrollView(context)
        scroll.addView(content)
        val dialog = AlertDialog.Builder(context).setView(scroll).create()
        var handled = false
        accept.setOnClickListener {
            handled = true
            dialog.dismiss()
            onAccept()
        }
        dispute.setOnClickListener {
            handled = true
            dialog.dismiss()
            onDispute()
        }
        dialog.setOnCancelListener {
            if (!handled) {
                handled = true
                onAccept()
            }
        }
        dialog.setOnShowListener { dialog.window?.setBackgroundDrawable(ColorDrawable(dialogColor)) }
        dialog.show()
        return dialog
    }
    private fun addRow(parent: LinearLayout, label: String, black: String, white: String, header: Boolean, total: Boolean) {
        val row = rowView(context)
        val first = textView(context, label, 15f, muteColor, header)
        first.gravity = Gravity.START
        row.addView(first, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        val blackView = textView(context, black, 15f, if (header) muteColor else inkColor, header || total)
        blackView.gravity = Gravity.END
        row.addView(blackView, LinearLayout.LayoutParams(context.dp(80), LinearLayout.LayoutParams.WRAP_CONTENT))
        val whiteView = textView(context, white, 15f, if (header) muteColor else inkColor, header || total)
        whiteView.gravity = Gravity.END
        row.addView(whiteView, LinearLayout.LayoutParams(context.dp(80), LinearLayout.LayoutParams.WRAP_CONTENT))
        parent.addView(row)
    }
}
