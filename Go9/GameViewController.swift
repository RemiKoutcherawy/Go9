import UIKit

/// Écran unique : l'humain joue Noir contre l'ordinateur (Blanc).
/// Le handicap s'ajuste tout seul : -1 si vous gagnez, +1 si vous perdez (ou abandonnez).
final class GameViewController: UIViewController {
    private let boardView = BoardView()
    private let statusLabel = UILabel()
    private let resultLabel = UILabel()          // sous le plateau : résultat, « Atari ! » ou « L'ordinateur passe »
    private let optionsButton = UIButton(configuration: .plain())
    private lazy var passButton = makeButton("Passer", #selector(passTapped))
    private lazy var resignButton = makeButton("Abandonner", #selector(resignTapped))
    private lazy var suggestButton = makeButton("Suggérer", #selector(suggestTapped))
    private lazy var moreButtons = UIStackView(arrangedSubviews: [resignButton, suggestButton])
    private var line = [GoBoard()] {             // toutes les positions de la partie
        didSet { suggestion = nil }              // une suggestion ne vaut que pour sa position
    }
    private var board: GoBoard { line[line.count - 1] }
    private var aiThinking = false
    private var resigned = false
    private var isOver: Bool { resigned || board.isGameOver }
    private var searchID = 0                     // pour ignorer un coup calculé pour une partie quittée
    private let human: Stone = .black

    private var result: FinalScore?              // décompte, une fois la partie finie
    private var lead: Float?                     // avance de Noir estimée, komi compris
    private var dead: Set<Int> = []              // pierres probablement mortes, d'après la même estimation
    private var territory: [Int: Stone] = [:]    // territoires probables, idem

    private enum Suggestion: Equatable { case searching, pass, move(Int) }
    private var suggestion: Suggestion?          // aide demandée par le bouton Suggérer

    /// Aides affichées pendant la partie (clés dans UserDefaults), désactivées au départ.
    private let showsTerritory = "showsTerritory", showsDead = "showsDead"

    private var gameHandicap = 0                 // handicap de la partie en cours

    /// Handicap de la prochaine partie, conservé d'un lancement à l'autre ; 5 au premier, soit 6 kyu et komi 0,5.
    /// 0 = partie égale (komi 6,5), 1 = sans komi, 2 à 5 = pierres de handicap.
    private var handicap: Int {
        get { UserDefaults.standard.object(forKey: "handicap") as? Int ?? 5 }
        set { UserDefaults.standard.set(min(max(newValue, 0), 5), forKey: "handicap") }
    }

    /// Rang indicatif du joueur, de 6 kyu (handicap 5) à 1 kyu (handicap 0).
    /// Échelle propre à l'app, non étalonnée sur un classement officiel.
    private func kyu(handicap: Int) -> Int { handicap + 1 }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        for (label, lines) in [(statusLabel, 3), (resultLabel, 2)] {
            label.font = .systemFont(ofSize: 34, weight: .semibold)
            label.textAlignment = .center
            label.numberOfLines = lines
            label.adjustsFontSizeToFitWidth = true
        }

        // Deux rangées : à cette taille, les boutons ne tiennent pas tous de front
        let buttons = UIStackView(arrangedSubviews: [
            UIStackView(arrangedSubviews: [passButton, makeButton("Annuler", #selector(undoTapped))]),
            moreButtons,
        ])
        buttons.axis = .vertical
        for stack in [buttons] + buttons.arrangedSubviews.compactMap({ $0 as? UIStackView }) {
            stack.distribution = .fillEqually
            stack.spacing = 8
        }

        optionsButton.configuration?.title = "Options"
        optionsButton.showsMenuAsPrimaryAction = true
        optionsButton.preferredMenuElementOrder = .fixed   // territoires en haut, même si le menu s'ouvre vers le haut
        optionsButton.configuration?.indicator = .popup
        optionsButton.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4)
        optionsButton.configuration?.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
            var attributes = $0
            attributes.font = UIFont.systemFont(ofSize: 34)
            return attributes
        }

        let aboutButton = UIButton(type: .infoLight)
        aboutButton.accessibilityLabel = "À propos"
        aboutButton.addTarget(self, action: #selector(aboutTapped), for: .touchUpInside)

        for v in [statusLabel, boardView, resultLabel, buttons, optionsButton, aboutButton] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
        }
        let g = view.safeAreaLayoutGuide
        // Place réservée aux textes les plus longs (fin de partie), pour que le plateau ne bouge jamais
        let above: CGFloat = 135, below: CGFloat = 238
        let fullWidth = boardView.widthAnchor.constraint(equalTo: g.widthAnchor, constant: -16)
        fullWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: g.topAnchor, constant: 8),
            statusLabel.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -16),

            boardView.centerXAnchor.constraint(equalTo: g.centerXAnchor),
            boardView.centerYAnchor.constraint(equalTo: g.centerYAnchor, constant: (above - below) / 2),
            boardView.heightAnchor.constraint(equalTo: boardView.widthAnchor),
            boardView.widthAnchor.constraint(lessThanOrEqualTo: g.widthAnchor, constant: -16),
            boardView.heightAnchor.constraint(lessThanOrEqualTo: g.heightAnchor, constant: -(above + below)),
            fullWidth,

            buttons.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 8),
            buttons.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -8),
            buttons.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -8),
            buttons.heightAnchor.constraint(equalToConstant: 96),

            resultLabel.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 16),
            resultLabel.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -16),
            resultLabel.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -4),

            optionsButton.topAnchor.constraint(equalTo: boardView.bottomAnchor),
            optionsButton.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 8),
            optionsButton.trailingAnchor.constraint(lessThanOrEqualTo: aboutButton.leadingAnchor),
            optionsButton.heightAnchor.constraint(equalToConstant: 48),

            aboutButton.centerYAnchor.constraint(equalTo: optionsButton.centerYAnchor),
            aboutButton.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -8),
            aboutButton.widthAnchor.constraint(equalToConstant: 44),
            aboutButton.heightAnchor.constraint(equalToConstant: 44),
        ])

        boardView.onTap = { [weak self] i in self?.humanPlays(i) }
        startNewGame()
    }

    // MARK: - Partie

    private func startNewGame() {
        searchID += 1
        aiThinking = false
        resigned = false
        result = nil
        lead = nil
        dead = []
        territory = [:]
        gameHandicap = handicap
        var start = GoBoard(size: 9, komi: gameHandicap == 0 ? 6.5 : 0.5)
        start.setHandicap(gameHandicap)
        line = [start]
        refresh()
        if board.toPlay != human { aiPlays() }
    }

    private func humanPlays(_ i: Int) {
        guard !aiThinking, !isOver, board.toPlay == human else { return }
        var next = board
        guard next.play(i) else { return }           // coup illégal : ignoré
        line.append(next)
        aiPlays()
    }

    private func aiPlays() {
        if board.isGameOver { countScore(); return }
        aiThinking = true
        refresh()
        searchID += 1
        let snapshot = line, id = searchID
        Task {
            let move = await Task.detached(priority: .userInitiated) {
                GoEngine.expert.chooseMove(line: snapshot)
            }.value
            guard id == searchID else { return }     // partie quittée ou abandonnée entre-temps
            aiThinking = false
            var next = board
            if let move { next.play(move) } else { next.pass() }
            line.append(next)
            if board.isGameOver { countScore() } else { refresh() }
        }
    }

    /// Décompte japonais après deux passes : l'arbitre repère les pierres mortes.
    private func countScore() {
        refresh()
        searchID += 1
        let snapshot = line, id = searchID
        Task {
            let score = await Task.detached(priority: .userInitiated) {
                GoEngine.referee.finalScore(snapshot)
            }.value
            guard id == searchID else { return }     // partie reprise ou quittée entre-temps
            result = score
            endGame()
        }
    }

    /// Met à jour l'avance estimée, affichée en haut pendant la partie, les territoires et les pierres mortes probables.
    private func estimate() {
        let snapshot = Array(line.suffix(6)), id = searchID, moves = line.count
        Task {
            let new = await Task.detached(priority: .userInitiated) {
                try? GoEngine.referee.judge(snapshot)
            }.value
            guard id == searchID, moves == line.count, !isOver else { return }
            let ownership = new?.ownership ?? []
            lead = new?.lead
            dead = ownership.isEmpty ? [] : board.deadStones(ownership: ownership, certainty: 0.9)
            territory = [:]
            for (i, o) in ownership.enumerated() where board.cells[i] == .empty && abs(o) > 0.6 {
                territory[i] = o > 0 ? .black : .white
            }
            showStatus()
            showHints()
        }
    }

    private func endGame() {
        suggestion = nil                             // une recherche en cours sera ignorée
        let won = !resigned && (result.map { $0.black > $0.white } ?? false)
        handicap = gameHandicap + (won ? -1 : 1)
        refresh()
    }

    /// Niveau après cette partie, score, handicap joué puis prochain : en haut de l'écran.
    private func summaryText() -> String {
        return "Niveau : \(kyu(handicap: handicap)) kyu\n"
            + (result.map { "Noir \(fmt($0.black)) – Blanc \(fmt($0.white))\n" } ?? "")
            + "Handicap : \(gameHandicap) → \(handicap)"
    }

    /// Résultat en une phrase, sur deux lignes : sous le plateau.
    private func resultText() -> String {
        if resigned { return "Vous avez perdu\npar abandon" }
        guard let s = result else { return "" }
        let margin = abs(s.black - s.white)
        return "Vous avez \(s.black > s.white ? "gagné" : "perdu")\nde \(fmt(margin)) point\(margin < 2 ? "" : "s")"
    }

    // MARK: - Boutons

    /// Passer ou, une fois la partie finie, Nouvelle.
    @objc private func passTapped() {
        if isOver { startNewGame(); return }
        guard !aiThinking, !isOver, board.toPlay == human else { return }
        var next = board
        next.pass()
        line.append(next)
        aiPlays()
    }

    @objc private func undoTapped() {
        if resigned {                                // reprendre la partie là où elle en était
            resigned = false
            handicap = gameHandicap
            refresh()
            if board.toPlay != human { aiPlays() }
            return
        }
        // Revenir à la dernière position où c'était à vous
        guard !aiThinking, let i = line.dropLast().lastIndex(where: { $0.toPlay == human }) else { return }
        searchID += 1                                // oublie un décompte ou une estimation en cours
        line.removeSubrange((i + 1)...)
        result = nil
        dead = []
        territory = [:]
        handicap = gameHandicap                      // la partie reprend : son résultat ne compte plus
        refresh()
    }

    /// Propose un coup, cherché avec la force de l'ordinateur.
    @objc private func suggestTapped() {
        guard !aiThinking, !isOver, board.toPlay == human, suggestion == nil else { return }
        suggestion = .searching
        showStatus()
        let snapshot = line, id = searchID, moves = line.count
        Task {
            let move = await Task.detached(priority: .userInitiated) {
                GoEngine.expert.chooseMove(line: snapshot)
            }.value
            guard id == searchID, moves == line.count, !isOver else { return }   // position quittée entre-temps
            suggestion = move.map { .move($0) } ?? .pass
            showStatus()
        }
    }

    /// Sans confirmation : Annuler reprend la partie.
    @objc private func resignTapped() {
        guard !isOver else { return }
        searchID += 1
        aiThinking = false
        resigned = true
        endGame()
    }

    @objc private func aboutTapped() {
        present(AboutViewController.embedded(), animated: true)
    }

    // MARK: - Affichage

    private func refresh() {
        boardView.board = board
        boardView.score = result
        passButton.configuration?.attributedTitle = buttonTitle(isOver ? "Nouvelle" : "Passer")
        moreButtons.alpha = isOver ? 0 : 1           // partie finie : plus rien à abandonner ni à suggérer
        let settings = UserDefaults.standard
        let options = [("Montrer les territoires", showsTerritory), ("Montrer les pierres mortes", showsDead)].map { title, key in
            UIAction(title: title, state: settings.bool(forKey: key) ? .on : .off) { [weak self] _ in
                settings.set(!settings.bool(forKey: key), forKey: key)
                self?.refresh()
            }
        }
        optionsButton.menu = UIMenu(children: options)
        showStatus()
        showHints()
        if !isOver && !aiThinking { estimate() }
    }

    /// Aides choisies : territoires, pierres mortes. En fin de partie, le décompte les remplace.
    private func showHints() {
        var hints: [Int: Stone] = [:]
        if !isOver && UserDefaults.standard.bool(forKey: showsTerritory) {
            hints = territory.filter { board.cells[$0.key] == .empty }       // un coup a pu être joué depuis
        }
        if !isOver && UserDefaults.standard.bool(forKey: showsDead) {
            for i in dead where board.cells[i] != .empty { hints[i] = board.cells[i].opponent }
        }
        boardView.hints = hints
    }

    /// Pierres mises en atari par le dernier coup, ou par celui d'avant si la réponse les y a laissées.
    private func ataris() -> Set<Int> {
        guard !isOver, line.count > 1 else { return [] }
        let k = line.count - 1
        var stones = line[k].newAtaris(since: line[k - 1])
        if k > 1 {
            stones.formUnion(line[k - 1].newAtaris(since: line[k - 2]).filter {
                board.cells[$0] == line[k - 1].cells[$0] && board.group(at: $0).liberties == 1
            })
        }
        return stones
    }

    private func showStatus() {
        boardView.ataris = ataris()
        if case .move(let i) = suggestion, !isOver { boardView.suggestion = i } else { boardView.suggestion = nil }
        if resigned || result != nil {
            statusLabel.text = summaryText()
            resultLabel.text = resultText()
        } else {
            statusLabel.text = "Rang : \(kyu(handicap: gameHandicap)) kyu\nScore : \(scoreText())"
            // Sans ce message, on ne saurait pas que passer à son tour termine la partie
            resultLabel.text = isOver ? "Décompte…"
                : suggestion == .searching ? "Recherche…"
                : suggestion == .pass ? "Suggestion : passer"
                : !aiThinking && board.consecutivePasses == 1 ? "L'ordinateur passe"
                : boardView.ataris.isEmpty ? nil : "Atari !"
        }
    }

    /// Avance estimée, vue de Noir et arrondie au point : +3 = vous menez de 3 points.
    private func scoreText() -> String {
        guard let lead else { return "–" }
        let points = Int(lead.rounded())
        return points > 0 ? "+\(points)" : points < 0 ? "−\(-points)" : "0"
    }

    private func buttonTitle(_ title: String) -> AttributedString {
        AttributedString(title, attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 26, weight: .medium)]))
    }

    private func makeButton(_ title: String, _ action: Selector) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.attributedTitle = buttonTitle(title)
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 2)
        let button = UIButton(configuration: config)
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    private func fmt(_ x: Double) -> String { x.formatted(.number.locale(Locale(identifier: "fr_FR"))) }
}
