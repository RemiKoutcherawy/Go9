package rk.go9
import kotlin.math.round
import rk.go9.engine.BLACK
import rk.go9.engine.FORCES
import rk.go9.engine.LevelSetup
enum class Language(val code: String, val displayName: String) {
    FRENCH("fr", "Français"),
    ENGLISH("en", "English")
}
object L10n {
    var current: Language = Language.FRENCH
    val pass get() = if (current == Language.FRENCH) "Passer" else "Pass"
    val undo get() = if (current == Language.FRENCH) "Annuler" else "Undo"
    val resign get() = if (current == Language.FRENCH) "Abandon" else "Resign"
    val hint get() = if (current == Language.FRENCH) "Conseil" else "Hint"
    val nextGame get() = if (current == Language.FRENCH) "Partie suivante" else "Next game"
    val yourTurn get() = if (current == Language.FRENCH) "À vous de jouer." else "Your turn."
    val computerThinking get() = if (current == Language.FRENCH) "L'ordinateur réfléchit…" else "Computer is thinking…"
    val computerPasses get() = if (current == Language.FRENCH) "L'ordinateur passe." else "Computer passes."
    val twoPasses get() = if (current == Language.FRENCH) "Deux passes…" else "Two passes…"
    val searchingMove get() = if (current == Language.FRENCH) "Recherche d'un coup…" else "Searching for a move…"
    val illegalKo get() = if (current == Language.FRENCH) "Coup interdit : ko." else "Illegal move: ko."
    val illegalMove get() = if (current == Language.FRENCH) "Coup interdit." else "Illegal move."
    val gameContinues get() = if (current == Language.FRENCH) "La partie continue. Jouez pour régler les groupes contestés, puis passez." else "Game continues. Play to settle the contested groups, then pass."
    val gameOver get() = if (current == Language.FRENCH) "Partie terminée." else "Game over."
    val unexpectedError get() = if (current == Language.FRENCH) "Erreur inattendue. Annulez le dernier coup ou rechargez l'application." else "Unexpected error. Undo the last move or reload the app."
    val tie get() = if (current == Language.FRENCH) "Égalité." else "Draw."
    val won get() = if (current == Language.FRENCH) "Gagné" else "Won"
    val lost get() = if (current == Language.FRENCH) "Perdu" else "Lost"
    val byResign get() = if (current == Language.FRENCH) "par abandon" else "by resignation"
    val congratulations get() = if (current == Language.FRENCH) "Félicitations, vous avez terminé le jeu !" else "Congratulations, you've completed the game!"
    val options get() = "Options"
    val score get() = "Score"
    val deadStones get() = if (current == Language.FRENCH) "Pierres mortes" else "Dead stones"
    val computer get() = if (current == Language.FRENCH) "Ordinateur" else "Computer"
    val forceChangeNote get() = if (current == Language.FRENCH) "Un changement en cours de partie vaut pour la partie suivante." else "A change mid-game applies to the next game."
    val language get() = if (current == Language.FRENCH) "Langue" else "Language"
    val privacyTitle get() = if (current == Language.FRENCH) "Politique de confidentialité de Go9" else "Go9 privacy policy"
    val privacyText get() = if (current == Language.FRENCH) "Go9 ne collecte, ne transmet et ne partage aucune donnée.\nL'app ne contient ni publicité, ni outil de mesure d'audience, ni suivi, et ne se connecte pas à Internet."
    else "Go9 does not collect, transmit or share any data.\nThe app contains no ads, no analytics and no tracking, and does not connect to the Internet."
    val close get() = if (current == Language.FRENCH) "Fermer" else "Close"
    val noGamesPlayed get() = if (current == Language.FRENCH) "Aucune partie jouée." else "No games played."
    val territory get() = if (current == Language.FRENCH) "Territoire" else "Territory"
    val prisoners get() = if (current == Language.FRENCH) "Prisonniers" else "Prisoners"
    val komi get() = "Komi"
    val total get() = "Total"
    val black get() = if (current == Language.FRENCH) "Noir" else "Black"
    val white get() = if (current == Language.FRENCH) "Blanc" else "White"
    val accept get() = if (current == Language.FRENCH) "Accepter" else "Accept"
    val dispute get() = if (current == Language.FRENCH) "Contester, continuer" else "Dispute, continue"
    val scorePending get() = "Score…"
    fun fmt(value: Double): String {
        val raw = if (value % 1.0 == 0.0) value.toLong().toString() else value.toString()
        return if (current == Language.FRENCH) raw.replace(".", ",") else raw
    }
    fun points(value: Double) = "${fmt(value)} point${if (value >= 2) "s" else ""}"
    fun blackWins(margin: Double) = if (current == Language.FRENCH) "Noir gagne de ${points(margin)}." else "Black wins by ${points(margin)}."
    fun whiteWins(margin: Double) = if (current == Language.FRENCH) "Blanc gagne de ${points(margin)}." else "White wins by ${points(margin)}."
    fun scoreLine(blackValue: Double, whiteValue: Double) = if (current == Language.FRENCH) "Score : Noir ${fmt(blackValue)}, Blanc ${fmt(whiteValue)}." else "Score: Black ${fmt(blackValue)}, White ${fmt(whiteValue)}."
    private fun plural(count: Int) = if (count > 1) "s" else ""
    fun gamesPlayed(count: Int, wins: Int, ties: Int): String {
        if (current == Language.FRENCH) {
            val draws = if (ties > 0) ", $ties égalité${plural(ties)}" else ""
            return "$count partie${plural(count)} jouée${plural(count)}, $wins victoire${plural(wins)}$draws."
        }
        val draws = if (ties > 0) ", $ties draw${plural(ties)}" else ""
        return "$count game${plural(count)} played, $wins win${plural(wins)}$draws."
    }
    fun statsText(stats: List<GameStat>): String {
        if (stats.isEmpty()) return noGamesPlayed
        return gamesPlayed(stats.size, stats.count { it.won }, stats.count { it.tie })
    }
    fun advice(reason: String?): String {
        if (current == Language.FRENCH) return when (reason) {
            "capture" -> "capturer"
            "ladder" -> "prendre en échelle"
            "save" -> "sauver la chaîne menacée"
            "connect" -> "relier vos groupes"
            "cut" -> "couper les groupes adverses"
            "eye" -> "faire un œil"
            "kill" -> "détruire l'œil adverse"
            "run" -> "renforcer le groupe faible"
            "center" -> "prendre le centre"
            "approach" -> "s'installer près du centre"
            else -> "le coup marqué"
        }
        return when (reason) {
            "capture" -> "capture"
            "ladder" -> "ladder capture"
            "save" -> "save the threatened chain"
            "connect" -> "connect your groups"
            "cut" -> "cut the opponent's groups"
            "eye" -> "make an eye"
            "kill" -> "destroy the opponent's eye"
            "run" -> "strengthen the weak group"
            "center" -> "take the center"
            "approach" -> "approach the center"
            else -> "the marked move"
        }
    }
    fun hintMessage(move: Int, reason: String?, chance: Double?): String {
        val chances = if (chance != null && chance != 0.0) " ${if (current == Language.FRENCH) "Vos chances" else "Your chances"}: ${round(chance * 100).toInt()} %." else ""
        val why = advice(reason)
        return if (move != 0) {
            if (current == Language.FRENCH) "Conseil : $why.$chances" else "Hint: $why.$chances"
        } else {
            if (current == Language.FRENCH) "Conseil : passer, plus aucun coup ne rapporte.$chances" else "Hint: pass, no move gains anything.$chances"
        }
    }
    fun levelLabel(setup: LevelSetup): String {
        val color = if (setup.human == BLACK) black else white
        if (current == Language.FRENCH) {
            val handicap = if (setup.stones > 0) " · ${setup.stones} pierre${if (setup.stones > 1) "s" else ""} de handicap" else ""
            return "${setup.kyu} kyu · vous jouez $color$handicap"
        }
        val handicap = if (setup.stones > 0) " · ${setup.stones} handicap stone${if (setup.stones > 1) "s" else ""}" else ""
        return "${setup.kyu} kyu · you play $color$handicap"
    }
    fun forceLabel(index: Int): String {
        if (index !in FORCES.indices) return ""
        if (current == Language.FRENCH) return FORCES[index].label
        return listOf("Easy", "Medium", "Strong")[index]
    }
    val forceLabels get() = FORCES.indices.map(::forceLabel)
}
