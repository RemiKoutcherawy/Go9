import Foundation
@preconcurrency import GoEngine

// MARK: - Language

enum Language: String, Codable, CaseIterable {
    case french = "fr"
    case english = "en"

    var displayName: String {
        switch self {
        case .french: return "French"
        case .english: return "English"
        }
    }
}

// MARK: - L10n

/// Chaînes localisées de l'interface. Miroir des textes de web/app.js et web/index.html.
/// La langue est portée par GamePrefs.language ; L10n.current est mis à jour
/// au chargement et au changement de langue.
enum L10n {
    /// Langue courante. Accédée uniquement depuis le main thread (UI),
    /// comme les variables globales scratch du moteur GoEngine.
    nonisolated(unsafe) static var current: Language = .french

    // MARK: Buttons

    static var pass: String { current == .french ? "Passer" : "Pass" }
    static var undo: String { current == .french ? "Annuler" : "Undo" }
    static var resign: String { current == .french ? "Abandon" : "Resign" }
    static var hint: String { current == .french ? "Conseil" : "Hint" }
    static var nextGame: String { current == .french ? "Partie suivante" : "Next game" }

    // MARK: Status messages

    static var yourTurn: String { current == .french ? "À vous de jouer." : "Your turn." }
    static var computerThinking: String { current == .french ? "L'ordinateur réfléchit…" : "Computer is thinking…" }
    static var computerPasses: String { current == .french ? "L'ordinateur passe." : "Computer passes." }
    static var twoPasses: String { current == .french ? "Deux passes…" : "Two passes…" }
    static var searchingMove: String { current == .french ? "Recherche d'un coup…" : "Searching for a move…" }
    static var illegalKo: String { current == .french ? "Coup interdit : ko." : "Illegal move: ko." }
    static var illegalMove: String { current == .french ? "Coup interdit." : "Illegal move." }
    static var gameContinues: String {
        current == .french
            ? "La partie continue. Jouez pour régler les groupes contestés, puis passez."
            : "Game continues. Play to settle the contested groups, then pass."
    }
    static var gameOver: String { current == .french ? "Partie terminée." : "Game over." }
    static var unexpectedError: String {
        current == .french
            ? "Erreur inattendue. Annulez le dernier coup ou rechargez la page."
            : "Unexpected error. Undo the last move or reload."
    }

    // MARK: Results

    static var tie: String { current == .french ? "Égalité." : "Draw." }
    static var won: String { current == .french ? "Gagné" : "Won" }
    static var lost: String { current == .french ? "Perdu" : "Lost" }
    static var byResign: String { current == .french ? "par abandon" : "by resignation" }
    static func points(_ n: Double) -> String {
        let formatted = String(n).replacingOccurrences(of: ".", with: current == .french ? "," : ".")
        if current == .french {
            return "\(formatted) point\(n >= 2 ? "s" : "")"
        }
        return "\(formatted) point\(n >= 2 ? "s" : "")"
    }
    static var congratulations: String {
        current == .french
            ? "Félicitations, vous avez terminé le parcours !"
            : "Congratulations, you've completed the path!"
    }
    static func blackWins(by margin: Double) -> String {
        current == .french
            ? "Noir gagne de \(points(margin))."
            : "Black wins by \(points(margin))."
    }
    static func whiteWins(by margin: Double) -> String {
        current == .french
            ? "Blanc gagne de \(points(margin))."
            : "White wins by \(points(margin))."
    }

    // MARK: Options

    static var options: String { current == .french ? "Options" : "Options" }
    static var score: String { current == .french ? "Score" : "Score" }
    static var deadStones: String { current == .french ? "Pierres mortes" : "Dead stones" }
    static var computer: String { current == .french ? "Ordinateur" : "Computer" }
    static var forceChangeNote: String {
        current == .french
            ? "Un changement en cours de partie vaut pour la partie suivante."
            : "A change mid-game applies to the next game."
    }
    static var language: String { current == .french ? "Langue" : "Language" }
    static var close: String { current == .french ? "Fermer" : "Close" }
    static var noGamesPlayed: String { current == .french ? "Aucune partie jouée." : "No games played." }

    static func gamesPlayed(_ count: Int, wins: Int, ties: Int) -> String {
        if current == .french {
            var s = "\(count) partie\(count > 1 ? "s" : "") jouée\(count > 1 ? "s" : ""), \(wins) victoire\(wins > 1 ? "s" : "")"
            if ties > 0 { s += ", \(ties) égalité\(ties > 1 ? "s" : "")" }
            return s + "."
        }
        var s = "\(count) game\(count > 1 ? "s" : "") played, \(wins) win\(wins > 1 ? "s" : "")"
        if ties > 0 { s += ", \(ties) draw\(ties > 1 ? "s" : "")" }
        return s + "."
    }

    // MARK: Score dialog

    static var territory: String { current == .french ? "Territoire" : "Territory" }
    static var prisoners: String { current == .french ? "Prisonniers" : "Prisoners" }
    static var komi: String { current == .french ? "Komi" : "Komi" }
    static var total: String { current == .french ? "Total" : "Total" }
    static var black: String { current == .french ? "Noir" : "Black" }
    static var white: String { current == .french ? "Blanc" : "White" }
    static var accept: String { current == .french ? "Accepter" : "Accept" }
    static var dispute: String { current == .french ? "Contester, continuer" : "Dispute, continue" }

    static func scoreLine(black: Double, white: Double) -> String {
        let b = String(black).replacingOccurrences(of: ".", with: current == .french ? "," : ".")
        let w = String(white).replacingOccurrences(of: ".", with: current == .french ? "," : ".")
        return current == .french
            ? "Score : Noir \(b), Blanc \(w)."
            : "Score: Black \(b), White \(w)."
    }

    static var scorePending: String { current == .french ? "Score…" : "Score…" }

    // MARK: Hint / advice

    static func advice(for reason: String?) -> String {
        guard let reason = reason else {
            return current == .french ? "le coup marqué" : "the marked move"
        }
        let fr: [String: String] = [
            "capture": "capturer", "ladder": "prendre en échelle",
            "save": "sauver la chaîne menacée", "connect": "relier vos groupes",
            "cut": "couper les groupes adverses", "eye": "faire un œil",
            "kill": "détruire l'œil adverse", "run": "renforcer le groupe faible",
            "center": "prendre le centre", "approach": "s'installer près du centre"
        ]
        let en: [String: String] = [
            "capture": "capture", "ladder": "ladder capture",
            "save": "save the threatened chain", "connect": "connect your groups",
            "cut": "cut the opponent's groups", "eye": "make an eye",
            "kill": "destroy the opponent's eye", "run": "strengthen the weak group",
            "center": "take the center", "approach": "approach the center"
        ]
        let dict = current == .french ? fr : en
        return dict[reason] ?? (current == .french ? "le coup marqué" : "the marked move")
    }

    static func hintMessage(move: Int, reason: String?, chance: Double?) -> String {
        let why = advice(for: reason)
        let chances = chance.map { " \(current == .french ? "Vos chances" : "Your chances"): \(Int(($0 * 100).rounded())) %." } ?? ""
        if move != 0 {
            return current == .french
                ? "Conseil : \(why).\(chances)"
                : "Hint: \(why).\(chances)"
        }
        return current == .french
            ? "Conseil : passer, plus aucun coup ne rapporte.\(chances)"
            : "Hint: pass, no move gains anything.\(chances)"
    }

    // MARK: Engine-provided labels (generated locally for localization)

    /// Label de niveau localisé, construit à partir des valeurs numériques
    /// de LevelSetup (le moteur retourne un label en français).
    static func levelLabel(setup: LevelSetup) -> String {
        let colorName = setup.human == BLACK
            ? (current == .french ? "Noir" : "Black")
            : (current == .french ? "Blanc" : "White")
        if current == .french {
            let handicap = setup.stones > 0
                ? " · \(setup.stones) pierre\(setup.stones > 1 ? "s" : "") de handicap"
                : ""
            return "\(setup.kyu) kyu · vous jouez \(colorName)\(handicap)"
        }
        let handicap = setup.stones > 0
            ? " · \(setup.stones) handicap stone\(setup.stones > 1 ? "s" : "")"
            : ""
        return "\(setup.kyu) kyu · you play \(colorName)\(handicap)"
    }

    /// Label de force localisé (le moteur retourne "Facile"/"Moyen"/"Fort").
    static func forceLabel(at index: Int) -> String {
        guard FORCES.indices.contains(index) else { return "" }
        if current == .french { return FORCES[index].label }
        let en = ["Easy", "Medium", "Strong"]
        return en.indices.contains(index) ? en[index] : FORCES[index].label
    }

    static var forceLabels: [String] {
        FORCES.indices.map { forceLabel(at: $0) }
    }
}
