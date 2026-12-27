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

    private var game = GameState()
    private var prefs = GamePrefs()
    private let engine = EngineClient()
    private var thinking = false
    private var reqId = 0
    private var markSeq = 0
    private let minimumReplyDelay = 0.15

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
        game.build()
    }

    private func fresh() -> GameState {
        let setup = setupOf()
        var s = GameState()
        s.moves = []
        s.human = setup.human
        s.komi = setup.komi
        s.stones = setup.stones
        s.strength = forceChoices[prefs.force].strength
        s.over = false
        s.result = ""
        s.hint = 0
        s.resume = 0
        s.scoring = nil
        s.marks = nil
        return s
    }

    private func save() {
        Persistence.saveState(prefs: prefs, game: game)
    }

    private func statusLine(_ text: String) {
        statusLabel.text = text
    }

    // MARK: - Render

    private func render() {
        let b = buildBoard()
        goban.board = b
        goban.scoring = game.scoring
        goban.marks = game.marks
        goban.showScore = prefs.showScore
        goban.showDead = prefs.showDead
        goban.hint = game.hint
        goban.setNeedsDisplay()

        levelLabel.text = L10n.levelLabel(setup: setupOf(game.over ? prefs.level : (game.levelAtStart ?? prefs.level)))

        let myTurn = !game.over && !thinking && game.scoring == nil && b.turn == game.human
        passButton.isHidden = game.over
        undoButton.isHidden = game.over
        suggestButton.isHidden = game.over
        resignButton.isHidden = game.over
        nextButton.isHidden = !game.over

        passButton.isEnabled = myTurn
        passButton.alpha = myTurn ? 1 : 0.45
        suggestButton.isEnabled = myTurn
        suggestButton.alpha = myTurn ? 1 : 0.45
        resignButton.isEnabled = myTurn
        resignButton.alpha = myTurn ? 1 : 0.45

        let canUndo = !game.over && !thinking && game.moves.indices.contains { game.mover($0) == game.human }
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
        if game.over || game.scoring != nil { return }
        if b.passes >= 2 && game.moves.count - game.resume >= 2 {
            startScoring()
            return
        }
        if b.turn != game.human {
            engineTurn()
            return
        }
        let last = game.moves.last ?? -1
        if last == passMove {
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
        let at = game.moves.count
        let movesSnapshot = game.moves
        let komi = game.komi
        let strength = game.strength
        let stones = game.stones
        let earliest = DispatchTime.now() + minimumReplyDelay

        engine.genmove(moves: movesSnapshot, komi: komi, level: strength, stones: stones) { [weak self] result in
            guard let self = self else { return }
            DispatchQueue.main.asyncAfter(deadline: max(earliest, .now())) {
                self.thinking = false
                guard self.game.moves.count == at, !self.game.over else {
                    self.render()
                    return
                }
                if result.resign == true {
                    self.finish(winner: self.game.human, byResign: true)
                    return
                }
                let b = self.buildBoard()
                let m = (result.move != 0 && wouldBeLegal(b, result.move, b.turn)) ? result.move : passMove
                self.game.moves.append(m)
                self.save()
                self.afterMove()
            }
        }
    }

    private func humanPlay(_ p: Int) {
        if game.over || thinking || game.scoring != nil { return }
        let b = buildBoard()
        if b.turn != game.human { return }
        if p != passMove {
            if b.c[p] == 1 || b.c[p] == 2 { return }
            var t = b
            if p == b.ko {
                statusLine(L10n.illegalKo)
                return
            }
            if !play(&t, p) {
                statusLine(L10n.illegalMove)
                return
            }
        }
        game.moves.append(p)
        game.hint = 0
        save()
        afterMove()
    }

    private func startScoring() {
        thinking = true
        render()
        statusLine(L10n.twoPasses)
        let movesSnapshot = game.moves
        let komi = game.komi
        let stones = game.stones

        engine.analyse(moves: movesSnapshot, komi: komi, stones: stones, inBackground: false) { [weak self] ownership in
            guard let self = self else { return }
            self.thinking = false
            if self.game.over { self.render(); return }
            let b = self.buildBoard()
            if b.passes < 2 { self.afterMove(); return }

            let own = ownership.map { Double($0) }
            let dead = deadStones(b, own)
            let score = territoryScore(b, dead, self.game.komi, own)
            self.game.scoring = ScoringInfo(dead: dead, score: score)
            self.render()
            self.showScoreDialog(score)
        }
    }

    // MARK: - Score Dialog

    private func showScoreDialog(_ score: TerritoryResult) {
        let vc = ScoreViewController(score: score, komi: game.komi)
        vc.onAccept = { [weak self] in
            guard let self = self, let sc = self.game.scoring else { return }
            let margin = sc.score.margin
            let leader = margin > 0 ? blackStone : whiteStone
            self.finish(winner: margin == 0 ? 0 : leader, byResign: false)
        }
        vc.onDispute = { [weak self] in
            guard let self = self else { return }
            self.game.scoring = nil
            self.game.marks = nil
            let b = self.buildBoard()
            if b.turn != self.game.human { self.game.moves.append(passMove) }
            self.game.resume = self.game.moves.count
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
        let verdict = winner == game.human ? L10n.won : L10n.lost
        if byResign { return "\(verdict) \(L10n.byResign)." }
        guard let sc = game.scoring else { return "\(verdict)." }
        let m = abs(sc.score.margin)
        if L10n.current == .french {
            return "\(verdict) de \(L10n.points(m))."
        }
        return "\(verdict) by \(L10n.points(m))."
    }

    private func finish(winner: UInt8, byResign: Bool) {
        if game.over { return }
        let tie = winner == 0
        let won = !tie && winner == game.human
        let before = prefs.level
        game.over = true
        game.result = tie ? "0" : "\(winner == 1 ? "B" : "W")+\(byResign ? "R" : "")"
        prefs.stats.append(GameStat(won: won, tie: tie, kyu: setupOf(before).kyu, strength: game.strength))
        if !tie {
            prefs.level = max(minLevel, min(maxLevel, prefs.level + (won ? 1 : -1)))
        }
        game.resultLine = resultSentence(winner: winner, byResign: byResign)
        if won && before == maxLevel {
            game.resultLine! += " " + L10n.congratulations
        }
        save()
        render()
        statusLine(game.resultLine ?? L10n.gameOver)
    }

    private func newGame() {
        game = fresh()
        game.levelAtStart = prefs.level
        save()
        afterMove()
    }

    // MARK: - Button Actions

    @objc private func didTapPass() { humanPlay(passMove) }

    @objc private func didTapUndo() {
        if thinking || game.over || game.scoring != nil { return }
        var i = game.moves.count
        while i > 0 && game.mover(i - 1) != game.human { i -= 1 }
        if i == 0 { return }
        game.moves = Array(game.moves.prefix(i - 1))
        game.resume = min(game.resume, game.moves.count)
        game.scoring = nil
        game.marks = nil
        game.hint = 0
        save()
        afterMove()
    }

    @objc private func didTapResign() {
        if game.over || thinking || game.scoring != nil { return }
        finish(winner: UInt8(3) - game.human, byResign: true)
    }

    @objc private func didTapSuggest() {
        if game.over || thinking || game.scoring != nil { return }
        let b = buildBoard()
        if b.turn != game.human { return }
        thinking = true
        render()
        statusLine(L10n.searchingMove)
        let at = game.moves.count
        let movesSnapshot = game.moves
        let komi = game.komi
        let stones = game.stones

        engine.hint(moves: movesSnapshot, komi: komi, stones: stones) { [weak self] result in
            guard let self = self else { return }
            self.thinking = false
            guard self.game.moves.count == at, !self.game.over else { self.render(); return }
            self.game.hint = result.move
            self.render()
            self.statusLine(L10n.hintMessage(move: result.move, reason: result.reason, chance: result.chance))
            if self.prefs.showScore || self.prefs.showDead { self.refreshMarks() }
        }
    }

    @objc private func didTapNext() {
        if game.over { newGame() }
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
            if !self.game.over && !self.thinking
                && !self.game.moves.indices.contains(where: { self.game.mover($0) == self.game.human }) {
                self.game.strength = forceChoices[value].strength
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
            engine.cancelBackground()
            game.marks = nil
            render()
            return
        }
        if let scoring = game.scoring {
            game.marks = scoring
            render()
            return
        }
        markSeq += 1
        let seq = markSeq
        let at = game.moves.count
        let movesSnapshot = game.moves
        let komi = game.komi
        let stones = game.stones

        engine.analyse(moves: movesSnapshot, komi: komi, stones: stones, inBackground: true) { [weak self] ownership in
            guard let self = self else { return }
            guard seq == self.markSeq, self.game.moves.count == at else { return }
            let b = self.buildBoard()
            let own = ownership.map { Double($0) }
            let dead = deadStones(b, own)
            let score = territoryScore(b, dead, self.game.komi, own)
            self.game.marks = ScoringInfo(dead: dead, score: score)
            self.render()
        }
    }

    private func scoreLineText() -> String? {
        let sc = game.scoring ?? game.marks
        guard let sc = sc else { return nil }
        return L10n.scoreLine(black: Double(sc.score.black), white: sc.score.white)
    }

    private func fillOptions() {
        let sc = game.scoring ?? game.marks
        let line = sc.map { L10n.scoreLine(black: Double($0.score.black), white: $0.score.white) } ?? L10n.scorePending
        scoreLabel.isHidden = !prefs.showScore
        scoreLabel.text = prefs.showScore ? line : ""
    }

    // MARK: - Start

    private func start() {
        prefs = Persistence.loadPrefs()
        L10n.current = prefs.language

        if let g = prefs.game, !g.over {
            game = g
            game.scoring = nil
            game.marks = nil
            game.hint = 0
            game.over = false
            if game.levelAtStart == nil { game.levelAtStart = prefs.level }
            afterMove()
        } else if let g = prefs.game, g.over {
            game = g
            game.scoring = nil
            game.marks = nil
            game.over = true
            if game.levelAtStart == nil { game.levelAtStart = prefs.level }
            render()
            statusLine(g.resultLine ?? L10n.gameOver)
            if prefs.showScore || prefs.showDead { refreshMarks() }
        } else {
            newGame()
        }
        fillOptions()
    }
}
