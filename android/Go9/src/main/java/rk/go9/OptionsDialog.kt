package rk.go9
import android.app.AlertDialog
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.drawable.ColorDrawable
import android.view.View
import android.view.ViewGroup
import android.widget.AdapterView
import android.widget.ArrayAdapter
import android.widget.CheckBox
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.Spinner
import android.widget.TextView
class OptionsDialog(
    private val context: Context,
    private val prefs: GamePrefs,
    private val levelText: String,
    private val scoreLine: String?,
    private val stats: List<GameStat>,
    private val onScore: (Boolean) -> Unit,
    private val onDead: (Boolean) -> Unit,
    private val onForce: (Int) -> Unit,
    private val onLanguage: (Language) -> Unit
) {
    fun show(): AlertDialog {
        val content = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(context.dp(20), context.dp(20), context.dp(20), context.dp(20))
        }
        content.addView(textView(context, L10n.options, 22f, inkColor, true))
        val score = CheckBox(context).apply {
            text = L10n.score
            isChecked = prefs.showScore
            setTextColor(inkColor)
            textSize = 16f
            buttonTintList = ColorStateList.valueOf(redColor)
            setOnCheckedChangeListener { _, value -> onScore(value) }
        }
        content.addView(score)
        val dead = CheckBox(context).apply {
            text = L10n.deadStones
            isChecked = prefs.showDead
            setTextColor(inkColor)
            textSize = 16f
            buttonTintList = ColorStateList.valueOf(redColor)
            setOnCheckedChangeListener { _, value -> onDead(value) }
        }
        content.addView(dead)
        var ready = false
        val force = Spinner(context)
        force.adapter = ArrayAdapter(context, android.R.layout.simple_spinner_item, L10n.forceLabels).apply {
            setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item)
        }
        force.setSelection(prefs.force)
        content.addView(labeledRow(context, L10n.computer, force))
        force.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
            override fun onItemSelected(parent: AdapterView<*>?, view: View?, position: Int, id: Long) {
                if (ready) onForce(position)
            }
            override fun onNothingSelected(parent: AdapterView<*>?) {
                // Une option reste toujours sélectionnée : rien à faire.
            }
        }
        content.addView(textView(context, L10n.forceChangeNote, 13f, muteColor))
        val language = Spinner(context)
        val languages = Language.entries.toList()
        language.adapter = ArrayAdapter(context, android.R.layout.simple_spinner_item, languages.map { it.displayName }).apply {
            setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item)
        }
        language.setSelection(languages.indexOf(prefs.language))
        content.addView(labeledRow(context, L10n.language, language))
        language.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
            override fun onItemSelected(parent: AdapterView<*>?, view: View?, position: Int, id: Long) {
                if (ready) onLanguage(languages[position])
            }
            override fun onNothingSelected(parent: AdapterView<*>?) {
                // Une option reste toujours sélectionnée : rien à faire.
            }
        }
        content.addView(textView(context, levelText, 15f, muteColor))
        val scoreLineView = textView(context, scoreLine ?: "", 15f, muteColor)
        scoreLineView.visibility = if (prefs.showScore && scoreLine != null) View.VISIBLE else View.GONE
        content.addView(scoreLineView)
        content.addView(textView(context, L10n.statsText(stats), 15f, muteColor))
        val privacyTitle = textView(context, L10n.privacyTitle, 15f, inkColor, true)
        privacyTitle.setPadding(0, context.dp(16), 0, 0)
        content.addView(privacyTitle)
        content.addView(textView(context, L10n.privacyText, 13f, muteColor))
        val scroll = ScrollView(context)
        scroll.addView(content, ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        val dialog = AlertDialog.Builder(context).setView(scroll).setNegativeButton(L10n.close, null).create()
        dialog.setOnShowListener {
            dialog.window?.setBackgroundDrawable(ColorDrawable(dialogColor))
            scroll.post { ready = true }
        }
        dialog.show()
        dialog.getButton(AlertDialog.BUTTON_NEGATIVE)?.setTextColor(redColor)
        return dialog
    }
    private fun labeledRow(context: Context, label: String, control: View): LinearLayout {
        val row = rowView(context)
        val labelView = textView(context, label, 16f)
        row.addView(labelView, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        row.addView(control, LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT))
        return row
    }
}
