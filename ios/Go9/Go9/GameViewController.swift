import UIKit
@preconcurrency import GoEngine

// MARK: - GameViewController

/// Écran principal de jeu. Miroir fonctionnel de web/app.js :
/// goban, barre de boutons, statut, options, score, flux de partie complet.
final class GameViewController: UIViewController {

    // MARK: - UI

    private let titleLabel = UILabel()
    private let gearButton = UIButton(type: .system)
    private let levelLabel = UILabel()
    private let scoreLabel = UILabel()
    private let goban = GobanView()
    private let statusLabel = UILabel()
    private let buttonStack = UIStackView()
    private let passButton = UIButton(type: .system)
    private let undoButton = UIButton(type: .system)
    private let resignButton = UIButton(type: .system)
    private let suggestButton = UIButton(type: .system)
    private let nextButton = UIButton(type: .system)

    // MARK: - State

    private var S = GameState()
    private var prefs = GamePrefs()
    private let engine = EngineClient()
    private var thinking = false
    private var reqId = 0
    private var markSeq = 0

    // Couleurs (mêmes valeurs que index.html)
    private let bgColor = UIColor(red: 0x14/255, green: 0x23/255, blue: 0x2A/255, alpha: 1)
    private let inkColor = UIColor(red: 0xF1/255, green: 0xEC/255, blue: 0xE2/255, alpha: 1)
    private let muteColor = UIColor(red: 0xB7/255, green: 0xC2/255, blue: 0xC0/255, alpha: 1)
    private let lineColor = UIColor(red: 0x2E/255, green: 0x49/255, blue: 0x52/255, alpha: 1)
    private let redColor = UIColor(red: 0xE4/255, green: 0x57/255, blue: 0x2E/255, alpha: 1)
    private let bg2Color = UIColor(red: 0x1C/255, green: 0x31/255, blue: 0x39/255, alpha: 1)

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = bgColor
        setupUI()
        start()
    }

    // MARK: - UI Setup

    private func setupUI() {
        // Header : titre + gear
        titleLabel.text = "Go 9×9"
        titleLabel.font = UIFont(name: "Georgia-Bold", size: 22) ?? .boldSystemFont(ofSize: 22)
        titleLabel.textColor = inkColor
        titleLabel.textAlignment = .center

        gearButton.setTitle("⚙", for: .normal)
        gearButton.titleLabel?.font = .systemFont(ofSize: 22)
        gearButton.tintColor = inkColor
        gearButton.addTarget(self, action: #selector(openOptions), for: .touchUpInside)

        let header = UIView()
        header.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(header)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        gearButton.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(titleLabel)
        header.addSubview(gearButton)

        // Niveau + score
        levelLabel.font = .systemFont(ofSize: 15)
        levelLabel.textColor = muteColor
        levelLabel.textAlignment = .center

        scoreLabel.font = .systemFont(ofSize: 15)
        scoreLabel.textColor = muteColor
        scoreLabel.textAlignment = .center
        scoreLabel.isHidden = true

        // Status
        statusLabel.font = .systemFont(ofSize: 16)
        statusLabel.textColor = inkColor
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0

        // Boutons
        configureButton(passButton, title: "Passer", main: true, action: #selector(didTapPass))
        configureButton(undoButton, title: "Annuler", main: false, action: #selector(didTapUndo))
        configureButton(resignButton, title: "Abandonner", main: false, action: #selector(didTapResign))
        configureButton(suggestButton, title: "Conseil", main: false, action: #selector(didTapSuggest))
        configureButton(nextButton, title: "Partie suivante", main: true, action: #selector(didTapNext))
        nextButton.isHidden = true

        buttonStack.axis = .horizontal
        buttonStack.distribution = .fillEqually
        buttonStack.spacing = 6
        buttonStack.translatesAutoresizingMaskIntoConstraints = false
        for b in [passButton, undoButton, resignButton, suggestButton, nextButton] {
            buttonStack.addArrangedSubview(b)
        }

        // Goban dans un conteneur qui remplit l'espace entre scoreLabel et statusLabel.
        // Le goban est centré verticalement et horizontalement dans ce conteneur.
        let gobanContainer = UIView()
        gobanContainer.translatesAutoresizingMaskIntoConstraints = false

        goban.translatesAutoresizingMaskIntoConstraints = false
        goban.onTap = { [weak self] p in self?.humanPlay(p) }
        gobanContainer.addSubview(goban)

        // Layout
        levelLabel.translatesAutoresizingMaskIntoConstraints = false
        scoreLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(levelLabel)
        view.addSubview(scoreLabel)
        view.addSubview(gobanContainer)
        view.addSubview(statusLabel)
        view.addSubview(buttonStack)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            header.heightAnchor.constraint(equalToConstant: 44),

            titleLabel.centerXAnchor.constraint(equalTo: header.centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            gearButton.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            gearButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            gearButton.widthAnchor.constraint(equalToConstant: 44),
            gearButton.heightAnchor.constraint(equalToConstant: 44),

            levelLabel.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 6),
            levelLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            levelLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            scoreLabel.topAnchor.constraint(equalTo: levelLabel.bottomAnchor, constant: 2),
            scoreLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            scoreLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            // Conteneur du goban : remplit l'espace entre scoreLabel et statusLabel
            gobanContainer.topAnchor.constraint(equalTo: scoreLabel.bottomAnchor, constant: 8),
            gobanContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            gobanContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            gobanContainer.bottomAnchor.constraint(equalTo: statusLabel.topAnchor, constant: -8),

            // Goban centré dans le conteneur, carré, taille = min(largeur dispo, hauteur dispo, 560)
            goban.centerXAnchor.constraint(equalTo: gobanContainer.centerXAnchor),
            goban.centerYAnchor.constraint(equalTo: gobanContainer.centerYAnchor),
            goban.heightAnchor.constraint(equalTo: goban.widthAnchor),

            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            buttonStack.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            buttonStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            buttonStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            buttonStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            buttonStack.heightAnchor.constraint(equalToConstant: 44),
        ])

        // Taille du goban : min(largeur conteneur - 24, hauteur conteneur, 560).
        // Les contraintes de largeur/hauteur sont en priorité haute (750) pour
        // permettre la réduction si l'espace manque. Le plafond 560 est requis.
        let gobanWidth = goban.widthAnchor.constraint(equalTo: gobanContainer.widthAnchor, constant: -24)
        gobanWidth.priority = .defaultHigh
        let gobanHeight = goban.heightAnchor.constraint(equalTo: gobanContainer.heightAnchor)
        gobanHeight.priority = .defaultHigh
        let gobanMaxWidth = goban.widthAnchor.constraint(lessThanOrEqualToConstant: 560)
        gobanMaxWidth.priority = .required
        let gobanMaxHeight = goban.heightAnchor.constraint(lessThanOrEqualTo: gobanContainer.heightAnchor)
        gobanMaxHeight.priority = .required
        NSLayoutConstraint.activate([gobanWidth, gobanHeight, gobanMaxWidth, gobanMaxHeight])
    }

    private func configureButton(_ button: UIButton, title: String, main: Bool, action: Selector) {
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        button.layer.cornerRadius = 8
        button.layer.borderWidth = 1
        if main {
            button.backgroundColor = redColor
            button.layer.borderColor = redColor.cgColor
            button.setTitleColor(.white, for: .normal)
        } else {
            button.backgroundColor = bg2Color
            button.layer.borderColor = lineColor.cgColor
            button.setTitleColor(inkColor, for: .normal)
        }
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    // MARK: - Helpers (miroir des fonctions de app.js)

    private func setupOf(_ level: Int? = nil) -> LevelSetup {
        levelSetup(level ?? prefs.level)
    }

    /// Construit le plateau via la queue moteur sérialisée.
    /// Évite les courses de données sur les variables globales scratch
    /// du moteur (replay/utilise mark, stack, stamp...).
    private func buildBoard() -> Board {
        engine.sync { S.build() }
    }

    private func fresh() -> GameState {
        let setup = setupOf()
        var s = GameState()
        s.moves = []
        s.human = 1
        s.komi = setup.komi
        s.stones = setup.stones
        s.strength = setup.strength
        s.over = false
        s.result = ""
        s.hint = 0
        s.resume = 0
        s.scoring = nil
        s.marks = nil
        return s
    }

    private func save() {
        Persistence.saveState(prefs: prefs, game: S)
    }

    private func statusLine(_ text: String) {
        statusLabel.text = text
    }

    private func fmt(_ v: Double) -> String {
        let s = String(v)
        return s.replacingOccurrences(of: ".", with: ",")
    }

    private func fmtInt(_ v: Int) -> String {
        String(v)
    }

    // MARK: - Render (miroir de render() dans app.js)

    private func render() {
        let b = buildBoard()
        goban.board = b
        goban.scoring = S.scoring
        goban.marks = S.marks
        goban.showScore = prefs.showScore
        goban.showDead = prefs.showDead
        goban.hint = S.hint
        goban.setNeedsDisplay()

        levelLabel.text = setupOf(S.over ? prefs.level : (S.levelAtStart ?? prefs.level)).label

        let myTurn = !S.over && !thinking && S.scoring == nil && b.turn == S.human
        passButton.isHidden = S.over
        undoButton.isHidden = S.over
        suggestButton.isHidden = S.over
        resignButton.isHidden = S.over
        nextButton.isHidden = !S.over

        passButton.isEnabled = myTurn
        passButton.alpha = myTurn ? 1 : 0.45
        suggestButton.isEnabled = myTurn
        suggestButton.alpha = myTurn ? 1 : 0.45
        resignButton.isEnabled = myTurn
        resignButton.alpha = myTurn ? 1 : 0.45

        let canUndo = !S.over && !thinking && S.moves.indices.contains { S.mover($0) == S.human }
        undoButton.isEnabled = canUndo
        undoButton.alpha = canUndo ? 1 : 0.45

        nextButton.isEnabled = !thinking
        nextButton.alpha = thinking ? 0.45 : 1

        fillOptions()
    }

    // MARK: - Flow (miroir de afterMove, engineTurn, humanPlay, etc.)

    private func afterMove() {
        let b = buildBoard()
        render()
        if S.over || S.scoring != nil { return }
        if b.passes >= 2 && S.moves.count - S.resume >= 2 {
            startScoring()
            return
        }
        if b.turn != S.human {
            engineTurn()
            return
        }
        let last = S.moves.last ?? -1
        if last == PASS {
            statusLine("L'ordinateur passe.")
        } else {
            statusLine("À vous de jouer.")
        }
        if prefs.showScore || prefs.showDead {
            refreshMarks()
        }
    }

    private func engineTurn() {
        thinking = true
        render()
        statusLine("L'ordinateur réfléchit…")
        let at = S.moves.count
        let movesSnapshot = S.moves
        let komi = S.komi
        let strength = S.strength
        let stones = S.stones

        engine.genmove(moves: movesSnapshot, komi: komi, level: strength, stones: stones) { [weak self] result in
            guard let self = self else { return }
            // Délai minimum de 280ms comme dans le web (lisibilité du coup joué)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                self.thinking = false
                // Annulation si l'état a changé pendant la réflexion (undo, etc.)
                guard self.S.moves.count == at, !self.S.over else {
                    self.render()
                    return
                }
                if result.resign == true {
                    self.finish(winner: self.S.human, byResign: true)
                    return
                }
                let b = self.buildBoard()
                let m = (result.move != 0 && self.engine.sync { wouldBeLegal(b, result.move, b.turn) }) ? result.move : PASS
                self.S.moves.append(m)
                self.save()
                self.afterMove()
            }
        }
    }

    private func humanPlay(_ p: Int) {
        if S.over || thinking || S.scoring != nil { return }
        let b = buildBoard()
        if b.turn != S.human { return }
        if p != PASS {
            if b.c[p] == 1 || b.c[p] == 2 { return }
            var t = b
            if p == b.ko {
                statusLine("Coup interdit : ko.")
                return
            }
            if !engine.sync({ play(&t, p) }) {
                statusLine("Coup interdit.")
                return
            }
        }
        S.moves.append(p)
        S.hint = 0
        save()
        afterMove()
    }

    private func startScoring() {
        thinking = true
        render()
        statusLine("Deux passes…")
        let movesSnapshot = S.moves
        let komi = S.komi
        let stones = S.stones

        engine.analyse(moves: movesSnapshot, komi: komi, stones: stones) { [weak self] ownership in
            guard let self = self else { return }
            self.thinking = false
            if self.S.over { self.render(); return }
            let b = self.buildBoard()
            if b.passes < 2 { self.afterMove(); return }

            let own = ownership.map { Double($0) }
            let (dead, score) = self.engine.sync { () -> (Set<Int>, TerritoryResult) in
                let dead = deadStones(b, own)
                let score = territoryScore(b, dead, self.S.komi, own)
                return (dead, score)
            }
            self.S.scoring = ScoringInfo(dead: dead, score: score)
            self.render()
            self.showScoreDialog(score)
        }
    }

    // MARK: - Score Dialog

    private func showScoreDialog(_ score: TerritoryResult) {
        let vc = ScoreViewController(score: score, komi: S.komi)
        vc.onAccept = { [weak self] in
            guard let self = self, let sc = self.S.scoring else { return }
            let margin = sc.score.margin
            let winner: UInt8 = margin == 0 ? 0 : (margin > 0 ? 1 : 2)
            self.finish(winner: winner, byResign: false)
        }
        vc.onDispute = { [weak self] in
            guard let self = self else { return }
            self.S.scoring = nil
            self.S.marks = nil
            let b = self.buildBoard()
            if b.turn != self.S.human { self.S.moves.append(PASS) }
            self.S.resume = self.S.moves.count
            self.save()
            self.render()
            self.statusLine("La partie continue. Jouez pour régler les groupes contestés, puis passez.")
            if self.prefs.showScore || self.prefs.showDead { self.refreshMarks() }
        }
        vc.modalPresentationStyle = .formSheet
        present(vc, animated: true)
    }

    // MARK: - Finish / Result

    private func resultSentence(winner: UInt8, byResign: Bool) -> String {
        if winner == 0 { return "Égalité." }
        let verdict = winner == S.human ? "Gagné" : "Perdu"
        if byResign { return "\(verdict) par abandon." }
        guard let sc = S.scoring else { return "\(verdict)." }
        let m = abs(sc.score.margin)
        return "\(verdict) de \(fmt(m)) point\(m >= 2 ? "s" : "")."
    }

    private func finish(winner: UInt8, byResign: Bool) {
        if S.over { return }
        let tie = winner == 0
        let won = !tie && winner == S.human
        let before = prefs.level
        S.over = true
        S.result = tie ? "0" : "\(winner == 1 ? "B" : "W")+\(byResign ? "R" : "")"
        prefs.stats.append(GameStat(won: won, tie: tie, level: before))
        if !tie {
            prefs.level = max(LEVEL_FLOOR, min(LEVEL_CEIL, prefs.level + (won ? 2 : -1)))
        }
        S.resultLine = resultSentence(winner: winner, byResign: byResign)
        save()
        render()
        statusLine(S.resultLine ?? "Partie terminée.")
    }

    private func newGame() {
        S = fresh()
        S.levelAtStart = prefs.level
        save()
        afterMove()
    }

    // MARK: - Button Actions

    @objc private func didTapPass() { humanPlay(PASS) }

    @objc private func didTapUndo() {
        if thinking || S.over || S.scoring != nil { return }
        var i = S.moves.count
        while i > 0 && S.mover(i - 1) != S.human { i -= 1 }
        if i == 0 { return }
        S.moves = Array(S.moves.prefix(i - 1))
        S.resume = min(S.resume, S.moves.count)
        S.scoring = nil
        S.marks = nil
        S.hint = 0
        save()
        afterMove()
    }

    @objc private func didTapResign() {
        if S.over || thinking || S.scoring != nil { return }
        finish(winner: UInt8(3) - S.human, byResign: true)
    }

    @objc private func didTapSuggest() {
        if S.over || thinking || S.scoring != nil { return }
        let b = buildBoard()
        if b.turn != S.human { return }
        thinking = true
        render()
        statusLine("Recherche d'un coup…")
        let at = S.moves.count
        let movesSnapshot = S.moves
        let komi = S.komi
        let stones = S.stones

        engine.hint(moves: movesSnapshot, komi: komi, stones: stones) { [weak self] result in
            guard let self = self else { return }
            self.thinking = false
            guard self.S.moves.count == at, !self.S.over else { self.render(); return }
            self.S.hint = result.move
            self.render()
            let advice = self.adviceText(for: result.reason)
            let chances = result.chance.map { " Vos chances : \(Int(($0 * 100).rounded())) %." } ?? ""
            if self.S.hint != 0 {
                self.statusLine("Conseil : \(advice).\(chances)")
            } else {
                self.statusLine("Conseil : passer, plus aucun coup ne rapporte.\(chances)")
            }
        }
    }

    @objc private func didTapNext() {
        if S.over { newGame() }
    }

    @objc private func openOptions() {
        let vc = OptionsViewController(prefs: prefs, currentLevel: setupOf().label,
                                        scoreLine: scoreLineText(), stats: prefs.stats)
        vc.onToggleScore = { [weak self] value in
            guard let self = self else { return }
            self.prefs.showScore = value
            self.save()
            self.render()
            self.refreshMarks()
        }
        vc.onToggleDead = { [weak self] value in
            guard let self = self else { return }
            self.prefs.showDead = value
            self.save()
            self.refreshMarks()
        }
        vc.modalPresentationStyle = .formSheet
        present(vc, animated: true) { [weak self] in
            if self?.prefs.showScore == true || self?.prefs.showDead == true {
                self?.refreshMarks()
            }
        }
    }

    // MARK: - Marks / Score refresh (miroir de refreshMarks dans app.js)

    private func refreshMarks() {
        if !prefs.showScore && !prefs.showDead {
            S.marks = nil
            render()
            return
        }
        if let scoring = S.scoring {
            S.marks = scoring
            render()
            return
        }
        markSeq += 1
        let seq = markSeq
        let at = S.moves.count
        let movesSnapshot = S.moves
        let komi = S.komi
        let stones = S.stones

        engine.analyse(moves: movesSnapshot, komi: komi, stones: stones) { [weak self] ownership in
            guard let self = self else { return }
            // Annulation si une analyse plus récente a été lancée ou si l'état a changé
            guard seq == self.markSeq, self.S.moves.count == at else { return }
            let b = self.buildBoard()
            let own = ownership.map { Double($0) }
            let (dead, score) = self.engine.sync { () -> (Set<Int>, TerritoryResult) in
                let dead = deadStones(b, own)
                let score = territoryScore(b, dead, self.S.komi, own)
                return (dead, score)
            }
            self.S.marks = ScoringInfo(dead: dead, score: score)
            self.render()
        }
    }

    private func scoreLineText() -> String? {
        let sc = S.scoring ?? S.marks
        guard let sc = sc else { return nil }
        return "Score : Noir \(fmt(Double(sc.score.black))), Blanc \(fmt(sc.score.white))."
    }

    private func fillOptions() {
        let sc = S.scoring ?? S.marks
        let line = sc.map { "Score : Noir \(fmt(Double($0.score.black))), Blanc \(fmt($0.score.white))." } ?? "Score…"
        scoreLabel.isHidden = !prefs.showScore
        scoreLabel.text = prefs.showScore ? line : ""
    }

    // MARK: - Start (miroir de start() dans app.js)

    private func start() {
        prefs = Persistence.loadPrefs()

        if let g = prefs.game, !g.over {
            S = g
            S.scoring = nil
            S.marks = nil
            S.hint = 0
            S.over = false
            if S.levelAtStart == nil { S.levelAtStart = prefs.level }
            afterMove()
        } else if let g = prefs.game, g.over {
            S = g
            S.scoring = nil
            S.marks = nil
            S.over = true
            if S.levelAtStart == nil { S.levelAtStart = prefs.level }
            render()
            statusLine(g.resultLine ?? "Partie terminée.")
            if prefs.showScore || prefs.showDead { refreshMarks() }
        } else {
            newGame()
        }
        fillOptions()
    }

    // MARK: - Advice (miroir de ADVICE dans app.js)

    private func adviceText(for reason: String?) -> String {
        guard let reason = reason else { return "le coup marqué" }
        let map = [
            "capture": "capturer",
            "ladder": "prendre en échelle",
            "save": "sauver la chaîne menacée",
            "connect": "relier vos groupes",
            "cut": "couper les groupes adverses",
            "eye": "faire un œil",
            "kill": "détruire l'œil adverse",
            "run": "renforcer le groupe faible",
            "center": "prendre le centre",
            "approach": "s'installer près du centre"
        ]
        return map[reason] ?? "le coup marqué"
    }
}
