package rk.go9
import android.app.Activity
import android.app.AlertDialog
import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import rk.go9.engine.AnswerRequest
import rk.go9.engine.AnswerResult
import rk.go9.engine.BLACK
import rk.go9.engine.Board
import rk.go9.engine.FORCES
import rk.go9.engine.GenmoveResult
import rk.go9.engine.LEVEL_CEIL
import rk.go9.engine.LEVEL_FLOOR
import rk.go9.engine.PASS
import rk.go9.engine.SIZE
import rk.go9.engine.WHITE
import rk.go9.engine.deadStones
import rk.go9.engine.levelSetup
import rk.go9.engine.play
import rk.go9.engine.replay
import rk.go9.engine.territoryScore
import rk.go9.engine.wouldBeLegal
private data class PlayValidation(val board: Board, val reason: String)
private data class ScoreComputation(val board: Board, val info: ScoringInfo)
class MainActivity : Activity() {
    private val engine = EngineClient()
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var prefs: GamePrefs
    private var state = GameState()
    private var board: Board? = null
    private var thinking = false
    private var destroyed = false
    private var requestSerial = 0
    private var stateVersion = 0
    private var markSeq = 0
    private var marksJob: Int? = null
    private var optionsDialog: AlertDialog? = null
    private var scoreDialog: AlertDialog? = null
    private lateinit var levelLabel: TextView
    private lateinit var scoreLabel: TextView
    private lateinit var statusLabel: TextView
    private lateinit var goban: GobanView
    private lateinit var gearButton: Button
    private lateinit var passButton: Button
    private lateinit var undoButton: Button
    private lateinit var resignButton: Button
    private lateinit var suggestButton: Button
    private lateinit var nextButton: Button
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestedOrientation = if (resources.getBoolean(R.bool.config_allow_landscape)) ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED else ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        setContentView(buildUi())
        start()
    }
    private fun buildUi(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setBackgroundColor(backgroundColor)
            setPadding(dp(16), dp(10), dp(16), dp(12))
            fitsSystemWindows = true
        }
        val header = FrameLayout(this)
        val title = textView(this, "Go 9×9", 22f, inkColor, true)
        title.gravity = Gravity.CENTER
        header.addView(title, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
        gearButton = Button(this).apply {
            text = "⚙"
            textSize = 22f
            setTextColor(inkColor)
            background = null
            contentDescription = L10n.options
            setOnClickListener { openOptions() }
        }
        header.addView(gearButton, FrameLayout.LayoutParams(dp(48), dp(48), Gravity.END or Gravity.CENTER_VERTICAL))
        root.addView(header, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(48)))
        levelLabel = textView(this, "", 15f, muteColor)
        levelLabel.gravity = Gravity.CENTER
        levelLabel.maxLines = 2
        root.addView(levelLabel, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply { topMargin = dp(6) })
        scoreLabel = textView(this, "", 15f, muteColor)
        scoreLabel.gravity = Gravity.CENTER
        scoreLabel.visibility = View.GONE
        root.addView(scoreLabel, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply { topMargin = dp(2) })
        val boardArea = FrameLayout(this)
        goban = GobanView(this)
        goban.onTap = { p -> humanPlay(p) }
        boardArea.addView(goban, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
        root.addView(boardArea, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f).apply {
            topMargin = dp(8)
            bottomMargin = dp(8)
        })
        statusLabel = textView(this, L10n.yourTurn, 16f, inkColor)
        statusLabel.gravity = Gravity.CENTER
        statusLabel.minHeight = dp(24)
        statusLabel.maxLines = 3
        root.addView(statusLabel, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))
        val buttons = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        passButton = buttonView(this, L10n.pass, true)
        undoButton = buttonView(this, L10n.undo)
        resignButton = buttonView(this, L10n.resign)
        suggestButton = buttonView(this, L10n.hint)
        nextButton = buttonView(this, L10n.nextGame, true)
        passButton.setOnClickListener { humanPlay(PASS) }
        undoButton.setOnClickListener { undo() }
        resignButton.setOnClickListener { resign() }
        suggestButton.setOnClickListener { suggestMove() }
        nextButton.setOnClickListener { if (state.over) newGame() }
        nextButton.visibility = View.GONE
        for (button in listOf(passButton, undoButton, resignButton, suggestButton, nextButton)) {
            buttons.addView(button, LinearLayout.LayoutParams(0, dp(48), 1f).apply {
                marginStart = dp(3)
                marginEnd = dp(3)
            })
        }
        root.addView(buttons, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply { topMargin = dp(8) })
        return root
    }
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (::prefs.isInitialized) render()
    }
    override fun onPause() {
        if (::prefs.isInitialized) save()
        super.onPause()
    }
    override fun onDestroy() {
        destroyed = true
        handler.removeCallbacksAndMessages(null)
        optionsDialog?.dismiss()
        scoreDialog?.dismiss()
        engine.close()
        super.onDestroy()
    }
    private fun setupOf(level: Int? = null) = levelSetup(level ?: prefs.level)
    private fun fresh(): GameState {
        val setup = setupOf()
        return GameState(human = setup.human, komi = setup.komi, stones = setup.stones, strength = FORCES[prefs.force].strength)
    }
    private fun save() {
        Persistence.saveState(this, prefs, state)
    }
    private fun statusLine(text: String) {
        statusLabel.text = text
    }
    private fun start() {
        prefs = Persistence.loadPrefs(this)
        L10n.current = prefs.language
        val saved = prefs.game
        prefs.game = null
        if (saved != null) {
            state = saved
            state.scoring = null
            state.marks = null
            state.hint = 0
            if (state.levelAtStart == null) state.levelAtStart = prefs.level
            afterMove()
        } else {
            newGame()
        }
        refreshButtonTitles()
    }
    private fun refreshButtonTitles() {
        passButton.text = L10n.pass
        undoButton.text = L10n.undo
        resignButton.text = L10n.resign
        suggestButton.text = L10n.hint
        nextButton.text = L10n.nextGame
        gearButton.contentDescription = L10n.options
    }
    private fun render() {
        val current = board
        goban.board = current
        goban.scoring = state.scoring
        goban.marks = state.marks
        goban.showScore = prefs.showScore
        goban.showDead = prefs.showDead
        goban.hint = state.hint
        goban.over = state.over
        goban.invalidate()
        levelLabel.text = L10n.levelLabel(setupOf(if (state.over) prefs.level else state.levelAtStart ?: prefs.level))
        val myTurn = current != null && !state.over && !thinking && state.scoring == null && current.turn == state.human
        passButton.visibility = if (state.over) View.GONE else View.VISIBLE
        undoButton.visibility = if (state.over) View.GONE else View.VISIBLE
        suggestButton.visibility = if (state.over) View.GONE else View.VISIBLE
        resignButton.visibility = if (state.over) View.GONE else View.VISIBLE
        nextButton.visibility = if (state.over) View.VISIBLE else View.GONE
        passButton.isEnabled = myTurn
        suggestButton.isEnabled = myTurn
        resignButton.isEnabled = myTurn
        val canUndo = !state.over && state.scoring == null && state.moves.indices.any { state.mover(it) == state.human }
        undoButton.isEnabled = canUndo
        nextButton.isEnabled = !thinking
        passButton.alpha = if (myTurn) 1f else 0.45f
        suggestButton.alpha = if (myTurn) 1f else 0.45f
        resignButton.alpha = if (myTurn) 1f else 0.45f
        undoButton.alpha = if (canUndo) 1f else 0.45f
        nextButton.alpha = if (thinking) 0.45f else 1f
        fillOptions()
    }
    private fun fillOptions() {
        val sc = state.scoring ?: state.marks
        val line = sc?.let { L10n.scoreLine(it.score.black.toDouble(), it.score.white) } ?: L10n.scorePending
        scoreLabel.visibility = if (prefs.showScore) View.VISIBLE else View.GONE
        scoreLabel.text = if (prefs.showScore) line else ""
    }
    private fun isCurrent(serial: Int, version: Int) = !destroyed && serial == requestSerial && version == stateVersion
    private fun fail(serial: Int, version: Int) {
        if (isCurrent(serial, version)) {
            thinking = false
            statusLine(L10n.unexpectedError)
            render()
        }
    }
    private fun cancelMarks() {
        markSeq++
        engine.cancel(marksJob)
        marksJob = null
    }
    private fun cancelOperation() {
        requestSerial++
        stateVersion++
        thinking = false
        engine.cancelAll()
        cancelMarks()
    }
    private fun afterMove() {
        val serial = ++requestSerial
        val version = stateVersion
        val moves = state.moves.toList()
        val stones = state.stones
        thinking = true
        render()
        engine.submit({ replay(moves, stones).b }, { current ->
            if (isCurrent(serial, version)) {
                board = current
                thinking = false
                afterMoveLoaded(current)
            }
        }, { fail(serial, version) })
    }
    private fun afterMoveLoaded(current: Board) {
        board = current
        render()
        if (state.over) {
            statusLine(state.resultLine ?: L10n.gameOver)
            if (prefs.showScore || prefs.showDead) refreshMarks()
            return
        }
        if (state.scoring != null) return
        if (current.passes >= 2 && state.moves.size - state.resume >= 2) {
            startScoring()
            return
        }
        if (current.turn != state.human) {
            engineTurn()
            return
        }
        statusLine(if (state.moves.lastOrNull() == PASS) L10n.computerPasses else L10n.yourTurn)
        if (prefs.showScore || prefs.showDead) refreshMarks()
    }
    private fun humanPlay(p: Int) {
        if (state.over || thinking || state.scoring != null) return
        val current = board ?: return
        if (current.turn != state.human) return
        val serial = ++requestSerial
        val version = stateVersion
        val moves = state.moves.toList()
        val stones = state.stones
        val human = state.human
        thinking = true
        render()
        engine.submit({
            val latest = replay(moves, stones).b
            val reason = when {
                latest.turn != human -> "turn"
                p != PASS && (latest.c[p] == BLACK || latest.c[p] == WHITE) -> "occupied"
                p != PASS && p == latest.ko -> "ko"
                else -> {
                    val test = latest.clone()
                    if (play(test, p)) "ok" else "illegal"
                }
            }
            PlayValidation(latest, reason)
        }, { validation ->
            if (isCurrent(serial, version)) {
                thinking = false
                board = validation.board
                when (validation.reason) {
                    "ok" -> {
                        state.moves.add(p)
                        state.hint = 0
                        stateVersion++
                        save()
                        afterMove()
                    }
                    "ko" -> {
                        statusLine(L10n.illegalKo)
                        render()
                    }
                    "occupied", "turn" -> render()
                    else -> {
                        statusLine(L10n.illegalMove)
                        render()
                    }
                }
            }
        }, { fail(serial, version) })
    }
    private fun engineTurn() {
        if (state.over || state.scoring != null) return
        val serial = ++requestSerial
        val version = stateVersion
        val at = state.moves.size
        val moves = state.moves.toList()
        val stones = state.stones
        val komi = state.komi
        val strength = state.strength
        thinking = true
        render()
        statusLine(L10n.computerThinking)
        val started = SystemClock.uptimeMillis()
        val request = AnswerRequest(kind = "genmove", moves = moves, komi = komi, level = strength, stones = stones, seed = EngineClient.makeSeed())
        engine.ask(request, { response ->
            if (isCurrent(serial, version)) {
                val result = (response.result as? AnswerResult.Move)?.result
                if (result == null) {
                    fail(serial, version)
                } else {
                    val delay = maxOf(0L, 280L - (SystemClock.uptimeMillis() - started))
                    handler.postDelayed({
                        if (isCurrent(serial, version)) {
                            if (result.resign == true) {
                                thinking = false
                                finish(state.human, true)
                            } else {
                                validateEngineMove(result, serial, version, at, moves, stones)
                            }
                        }
                    }, delay)
                }
            }
        }, { fail(serial, version) })
    }
    private fun validateEngineMove(result: GenmoveResult, serial: Int, version: Int, at: Int, moves: List<Int>, stones: Int) {
        engine.submit({
            val current = replay(moves, stones).b
            val move = if (result.move != PASS && wouldBeLegal(current, result.move, current.turn)) result.move else PASS
            current to move
        }, { validated ->
            if (isCurrent(serial, version) && state.moves.size == at) {
                thinking = false
                board = validated.first
                state.moves.add(validated.second)
                stateVersion++
                save()
                afterMove()
            }
        }, { fail(serial, version) })
    }
    private fun startScoring() {
        val serial = ++requestSerial
        val version = stateVersion
        val at = state.moves.size
        val moves = state.moves.toList()
        val stones = state.stones
        val komi = state.komi
        thinking = true
        render()
        statusLine(L10n.twoPasses)
        engine.ask(AnswerRequest(kind = "analyse", moves = moves, komi = komi, level = state.strength, stones = stones, seed = EngineClient.makeSeed()), { response ->
            if (isCurrent(serial, version)) {
                val ownership = (response.result as? AnswerResult.Analyse)?.ownership
                if (ownership == null) {
                    fail(serial, version)
                } else {
                    engine.submit({
                        val current = replay(moves, stones).b
                        if (current.passes < 2) null else {
                            val own = DoubleArray(SIZE) { ownership[it].toDouble() }
                            val dead = deadStones(current, own)
                            ScoreComputation(current, ScoringInfo(dead, territoryScore(current, dead, komi, own)))
                        }
                    }, { computed ->
                        if (isCurrent(serial, version) && state.moves.size == at) {
                            thinking = false
                            if (computed == null) {
                                afterMove()
                            } else {
                                board = computed.board
                                state.scoring = computed.info
                                render()
                                showScoreDialog(computed.info)
                            }
                        }
                    }, { fail(serial, version) })
                }
            }
        }, { fail(serial, version) })
    }
    private fun showScoreDialog(info: ScoringInfo) {
        scoreDialog = ScoreDialog(this, info.score, state.komi, { acceptScore() }, { disputeScore() }).show()
    }
    private fun acceptScore() {
        val info = state.scoring ?: return
        scoreDialog = null
        val margin = info.score.margin
        finish(if (margin == 0.0) 0 else if (margin > 0) BLACK else WHITE, false)
    }
    private fun disputeScore() {
        if (state.over) return
        scoreDialog = null
        cancelOperation()
        state.scoring = null
        state.marks = null
        val current = board
        if (current != null && current.turn != state.human) state.moves.add(PASS)
        state.resume = state.moves.size
        save()
        val serial = ++requestSerial
        val version = stateVersion
        val moves = state.moves.toList()
        val stones = state.stones
        thinking = true
        render()
        engine.submit({ replay(moves, stones).b }, { latest ->
            if (isCurrent(serial, version)) {
                board = latest
                thinking = false
                render()
                statusLine(L10n.gameContinues)
                if (prefs.showScore || prefs.showDead) refreshMarks()
            }
        }, { fail(serial, version) })
    }
    private fun resultSentence(winner: Int, byResign: Boolean): String {
        if (winner == 0) return L10n.tie
        val verdict = if (winner == state.human) L10n.won else L10n.lost
        if (byResign) return "$verdict ${L10n.byResign}."
        val info = state.scoring ?: return "$verdict."
        val margin = kotlin.math.abs(info.score.margin)
        return if (L10n.current == Language.FRENCH) "$verdict de ${L10n.points(margin)}." else "$verdict by ${L10n.points(margin)}."
    }
    private fun finish(winner: Int, byResign: Boolean) {
        if (state.over) return
        cancelOperation()
        val tie = winner == 0
        val won = !tie && winner == state.human
        val before = prefs.level
        state.over = true
        state.result = if (tie) "0" else "${if (winner == BLACK) "B" else "W"}+${if (byResign) "R" else ""}"
        prefs.stats.add(GameStat(won, tie, setupOf(before).kyu, state.strength))
        if (!tie) prefs.level = maxOf(LEVEL_FLOOR, minOf(LEVEL_CEIL, prefs.level + if (won) 1 else -1))
        state.resultLine = resultSentence(winner, byResign)
        if (won && before == LEVEL_CEIL) state.resultLine += " ${L10n.congratulations}"
        save()
        render()
        statusLine(state.resultLine ?: L10n.gameOver)
    }
    private fun newGame() {
        cancelOperation()
        state = fresh()
        state.levelAtStart = prefs.level
        board = null
        save()
        afterMove()
    }
    private fun undo() {
        if (state.over || state.scoring != null) return
        if (state.moves.indices.none { state.mover(it) == state.human }) return
        cancelOperation()
        var i = state.moves.size
        while (i > 0 && state.mover(i - 1) != state.human) i--
        if (i == 0) return
        state.moves = state.moves.subList(0, i - 1).toMutableList()
        state.resume = minOf(state.resume, state.moves.size)
        state.scoring = null
        state.marks = null
        state.hint = 0
        save()
        afterMove()
    }
    private fun resign() {
        if (state.over || thinking || state.scoring != null) return
        finish(3 - state.human, true)
    }
    private fun suggestMove() {
        if (state.over || thinking || state.scoring != null) return
        val current = board ?: return
        if (current.turn != state.human) return
        val serial = ++requestSerial
        val version = stateVersion
        val at = state.moves.size
        val moves = state.moves.toList()
        val stones = state.stones
        val komi = state.komi
        thinking = true
        render()
        statusLine(L10n.searchingMove)
        engine.ask(AnswerRequest(kind = "hint", moves = moves, komi = komi, level = state.strength, stones = stones, seed = EngineClient.makeSeed()), { response ->
            if (isCurrent(serial, version) && state.moves.size == at) {
                val result = (response.result as? AnswerResult.Move)?.result
                if (result == null) {
                    fail(serial, version)
                } else {
                    thinking = false
                    state.hint = result.move
                    render()
                    statusLine(L10n.hintMessage(result.move, result.reason, result.chance))
                    if (prefs.showScore || prefs.showDead) refreshMarks()
                }
            }
        }, { fail(serial, version) })
    }
    private fun openOptions() {
        if (optionsDialog?.isShowing == true) return
        optionsDialog = OptionsDialog(this, prefs, L10n.levelLabel(setupOf()), scoreLineText(), prefs.stats, { value ->
            prefs.showScore = value
            save()
            render()
            refreshMarks()
        }, { value ->
            prefs.showDead = value
            save()
            render()
            refreshMarks()
        }, { value ->
            prefs.force = value
            if (!state.over && !thinking && state.moves.indices.none { state.mover(it) == state.human }) state.strength = FORCES[value].strength
            save()
        }, { value ->
            prefs.language = value
            L10n.current = value
            save()
            refreshButtonTitles()
            render()
            optionsDialog?.dismiss()
            optionsDialog = null
            openOptions()
        }).show()
        if (prefs.showScore || prefs.showDead) refreshMarks()
    }
    private fun scoreLineText(): String? {
        val sc = state.scoring ?: state.marks ?: return null
        return L10n.scoreLine(sc.score.black.toDouble(), sc.score.white)
    }
    private fun markCurrent(seq: Int, game: GameState, version: Int, at: Int) = !destroyed && seq == markSeq && state === game && stateVersion == version && state.moves.size == at
    private fun refreshMarks() {
        if (!prefs.showScore && !prefs.showDead) {
            cancelMarks()
            state.marks = null
            render()
            return
        }
        if (state.scoring != null) {
            state.marks = state.scoring
            render()
            return
        }
        cancelMarks()
        val seq = ++markSeq
        val version = stateVersion
        val at = state.moves.size
        val game = state
        val moves = state.moves.toList()
        val stones = state.stones
        val komi = state.komi
        marksJob = engine.ask(AnswerRequest(kind = "analyse", moves = moves, komi = komi, level = state.strength, stones = stones, seed = EngineClient.makeSeed()), { response ->
            if (markCurrent(seq, game, version, at)) {
                val ownership = (response.result as? AnswerResult.Analyse)?.ownership
                if (ownership != null) {
                    marksJob = engine.submit({
                        val current = replay(moves, stones).b
                        val own = DoubleArray(SIZE) { ownership[it].toDouble() }
                        val dead = deadStones(current, own)
                        current to ScoringInfo(dead, territoryScore(current, dead, komi, own))
                    }, { computed ->
                        marksJob = null
                        if (markCurrent(seq, game, version, at)) {
                            board = computed.first
                            state.marks = computed.second
                            render()
                        }
                    }, {
                        marksJob = null
                    })
                }
            }
        }, {
            marksJob = null
        })
    }
}
