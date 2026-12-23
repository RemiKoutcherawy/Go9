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

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        gearButton.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(titleLabel)
        header.addSubview(gearButton)

        NSLayoutConstraint.activate([
            header.heightAnchor.constraint(equalToConstant: 44),
            titleLabel.centerXAnchor.constraint(equalTo: header.centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            gearButton.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -16),
            gearButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            gearButton.widthAnchor.constraint(equalToConstant: 44),
            gearButton.heightAnchor.constraint(equalToConstant: 44),
        ])

        levelLabel.font = .systemFont(ofSize: 15)
        levelLabel.textColor = muteColor
        levelLabel.textAlignment = .center
        levelLabel.numberOfLines = 0

        scoreLabel.font = .systemFont(ofSize: 15)
        scoreLabel.textColor = muteColor
        scoreLabel.textAlignment = .center
        scoreLabel.isHidden = true

        statusLabel.font = .systemFont(ofSize: 16)
        statusLabel.textColor = inkColor
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.text = L10n.yourTurn

        configureButton(passButton, title: L10n.pass, main: true, action: #selector(didTapPass))
        configureButton(undoButton, title: L10n.undo, main: false, action: #selector(didTapUndo))
        configureButton(resignButton, title: L10n.resign, main: false, action: #selector(didTapResign))
        configureButton(suggestButton, title: L10n.hint, main: false, action: #selector(didTapSuggest))
        configureButton(nextButton, title: L10n.nextGame, main: true, action: #selector(didTapNext))
        nextButton.isHidden = true

        buttonStack.axis = .horizontal
        buttonStack.distribution = .fillEqually
        buttonStack.spacing = 6
        buttonStack.translatesAutoresizingMaskIntoConstraints = false
        for b in [passButton, undoButton, resignButton, suggestButton, nextButton] {
            buttonStack.addArrangedSubview(b)
        }
        buttonStack.heightAnchor.constraint(equalToConstant: 44).isActive = true

        goban.translatesAutoresizingMaskIntoConstraints = false
        goban.onTap = { [weak self] p in self?.humanPlay(p) }

        let spacerTop = UIView()
        spacerTop.translatesAutoresizingMaskIntoConstraints = false
        let spacerBottom = UIView()
        spacerBottom.translatesAutoresizingMaskIntoConstraints = false

        let mainStack = UIStackView(arrangedSubviews: [
            header, levelLabel, scoreLabel,
            spacerTop, goban, spacerBottom,
            statusLabel, buttonStack
        ])
        mainStack.axis = .vertical
        mainStack.spacing = 8
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mainStack)

        goban.centerXAnchor.constraint(equalTo: mainStack.centerXAnchor).isActive = true

        let gobanWidth = goban.widthAnchor.constraint(equalTo: mainStack.widthAnchor, constant: -24)
        gobanWidth.priority = .defaultHigh
        let gobanMaxWidth = goban.widthAnchor.constraint(lessThanOrEqualToConstant: 560)
        gobanMaxWidth.priority = .required
        let gobanAspect = goban.heightAnchor.constraint(equalTo: goban.widthAnchor)
        gobanAspect.priority = .required
        NSLayoutConstraint.activate([gobanWidth, gobanMaxWidth, gobanAspect])

        let spacerEqual = spacerTop.heightAnchor.constraint(equalTo: spacerBottom.heightAnchor)
        spacerEqual.priority = .defaultLow
        spacerEqual.isActive = true
        spacerTop.setContentHuggingPriority(.defaultLow, for: .vertical)
        spacerBottom.setContentHuggingPriority(.defaultLow, for: .vertical)

        NSLayoutConstraint.activate([
            mainStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            mainStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            mainStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            mainStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
        ])
    }

    private func configureButton(_ button: UIButton, title: String, main: Bool, action: Selector) {
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.7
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

    // MARK: - Helpers

    private func setupOf(_ level: Int? = nil) -> LevelSetup {
        levelSetup(level ?? prefs.level)
    }

    private func buildBoard() -> Board {
        engine.sync { S.build() }
    }

    private func fresh() -> GameState {
        let setup = setupOf()
        var s = GameState()
        s.moves = []
        s.human = setup.human
        s.komi = setup.komi
        s.stones = setup.stones
        s.strength = FORCES[prefs.force].strength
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

    // MARK: - Render

    private func render() {
        let b = buildBoard()
        goban.board = b
        goban.scoring = S.scoring
        goban.marks = S.marks
        goban.showScore = prefs.showScore
        goban.showDead = prefs.showDead
        goban.hint = S.hint
        goban.setNeedsDisplay()

        levelLabel.text = L10n.levelLabel(setup: setupOf(S.over ? prefs.level : (S.levelAtStart ?? prefs.level)))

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

    /// Met à jour les titres des boutons après un changement de langue.
    private func refreshButtonTitles() {
        passButton.setTitle(L10n.pass, for: .normal)
        undoButton.setTitle(L10n.undo, for: .normal)
        resignButton.setTitle(L10n.resign, for: .normal)
        suggestButton.setTitle(L10n.hint, for: .normal)
        nextButton.setTitle(L10n.nextGame, for: .normal)
    }

    // MARK: - Flow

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
            statusLine(L10n.computerPasses)
        } else {
            statusLine(L10n.yourTurn)
        }
        if prefs.showScore || prefs.showDead {
            refreshMarks()
        }
    }

    private func engineTurn() {
        thinking = true
        render()
        statusLine(L10n.computerThinking)
        let at = S.moves.count
        let movesSnapshot = S.moves
        let komi = S.komi
        let strength = S.strength
        let stones = S.stones

        engine.genmove(moves: movesSnapshot, komi: komi, level: strength, stones: stones) { [weak self] result in
            guard let self = self else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                self.thinking = false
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
                statusLine(L10n.illegalKo)
                return
            }
            if !engine.sync({ play(&t, p) }) {
                statusLine(L10n.illegalMove)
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
        statusLine(L10n.twoPasses)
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
            self.statusLine(L10n.gameContinues)
            if self.prefs.showScore || self.prefs.showDead { self.refreshMarks() }
        }
        vc.modalPresentationStyle = .formSheet
        present(vc, animated: true)
    }

    // MARK: - Finish / Result

    private func resultSentence(winner: UInt8, byResign: Bool) -> String {
        if winner == 0 { return L10n.tie }
        let verdict = winner == S.human ? L10n.won : L10n.lost
        if byResign { return "\(verdict) \(L10n.byResign)." }
        guard let sc = S.scoring else { return "\(verdict)." }
        let m = abs(sc.score.margin)
        if L10n.current == .french {
            return "\(verdict) de \(L10n.points(m))."
        }
        return "\(verdict) by \(L10n.points(m))."
    }

    private func finish(winner: UInt8, byResign: Bool) {
        if S.over { return }
        let tie = winner == 0
        let won = !tie && winner == S.human
        let before = prefs.level
        S.over = true
        S.result = tie ? "0" : "\(winner == 1 ? "B" : "W")+\(byResign ? "R" : "")"
        prefs.stats.append(GameStat(won: won, tie: tie, kyu: setupOf(before).kyu, strength: S.strength))
        if !tie {
            prefs.level = max(LEVEL_FLOOR, min(LEVEL_CEIL, prefs.level + (won ? 1 : -1)))
        }
        S.resultLine = resultSentence(winner: winner, byResign: byResign)
        if won && before == LEVEL_CEIL {
            S.resultLine! += " " + L10n.congratulations
        }
        save()
        render()
        statusLine(S.resultLine ?? L10n.gameOver)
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
        statusLine(L10n.searchingMove)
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
            self.statusLine(L10n.hintMessage(move: result.move, reason: result.reason, chance: result.chance))
        }
    }

    @objc private func didTapNext() {
        if S.over { newGame() }
    }

    @objc private func openOptions() {
        let vc = OptionsViewController(prefs: prefs,
                                        currentLevel: L10n.levelLabel(setup: setupOf()),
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
        vc.onForceChange = { [weak self] value in
            guard let self = self else { return }
            self.prefs.force = value
            if !self.S.over && !self.thinking
                && !self.S.moves.indices.contains(where: { self.S.mover($0) == self.S.human }) {
                self.S.strength = FORCES[value].strength
            }
            self.save()
        }
        vc.onLanguageChange = { [weak self] language in
            guard let self = self else { return }
            self.prefs.language = language
            L10n.current = language
            self.save()
            self.refreshButtonTitles()
            self.render()
        }
        vc.modalPresentationStyle = .formSheet
        present(vc, animated: true) { [weak self] in
            if self?.prefs.showScore == true || self?.prefs.showDead == true {
                self?.refreshMarks()
            }
        }
    }

    // MARK: - Marks / Score refresh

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
        return L10n.scoreLine(black: Double(sc.score.black), white: sc.score.white)
    }

    private func fillOptions() {
        let sc = S.scoring ?? S.marks
        let line = sc.map { L10n.scoreLine(black: Double($0.score.black), white: $0.score.white) } ?? L10n.scorePending
        scoreLabel.isHidden = !prefs.showScore
        scoreLabel.text = prefs.showScore ? line : ""
    }

    // MARK: - Start

    private func start() {
        prefs = Persistence.loadPrefs()
        L10n.current = prefs.language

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
            statusLine(g.resultLine ?? L10n.gameOver)
            if prefs.showScore || prefs.showDead { refreshMarks() }
        } else {
            newGame()
        }
        fillOptions()
    }
}
