import UIKit
@preconcurrency import GoEngine

// MARK: - OptionsViewController

/// Écran d'options, miroir du dialog #dOpts dans web/index.html.
/// Cases à cocher Score / Pierres mortes, niveau courant, statistiques.
final class OptionsViewController: UIViewController {

    var onToggleScore: ((Bool) -> Void)?
    var onToggleDead: ((Bool) -> Void)?

    private let prefs: GamePrefs
    private let levelText: String
    private let scoreLine: String?
    private let stats: [GameStat]

    private let scoreSwitch = UISwitch()
    private let deadSwitch = UISwitch()

    init(prefs: GamePrefs, currentLevel: String, scoreLine: String?, stats: [GameStat]) {
        self.prefs = prefs
        self.levelText = currentLevel
        self.scoreLine = scoreLine
        self.stats = stats
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0x1F/255, green: 0x34/255, blue: 0x3C/255, alpha: 1)
        setupUI()
    }

    private func setupUI() {
        let inkColor = UIColor(red: 0xF1/255, green: 0xEC/255, blue: 0xE2/255, alpha: 1)
        let muteColor = UIColor(red: 0xB7/255, green: 0xC2/255, blue: 0xC0/255, alpha: 1)
        let redColor = UIColor(red: 0xE4/255, green: 0x57/255, blue: 0x2E/255, alpha: 1)

        let title = UILabel()
        title.text = "Options"
        title.font = UIFont(name: "Georgia-Bold", size: 22) ?? .boldSystemFont(ofSize: 22)
        title.textColor = inkColor

        // Ligne Score
        let scoreLabel = UILabel()
        scoreLabel.text = "Score"
        scoreLabel.font = .systemFont(ofSize: 16)
        scoreLabel.textColor = inkColor
        scoreSwitch.isOn = prefs.showScore
        scoreSwitch.addTarget(self, action: #selector(scoreToggled), for: .valueChanged)

        let scoreRow = UIStackView(arrangedSubviews: [scoreLabel, scoreSwitch])
        scoreRow.axis = .horizontal
        scoreRow.spacing = 10
        scoreRow.alignment = .center
        scoreLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        // Ligne Pierres mortes
        let deadLabel = UILabel()
        deadLabel.text = "Pierres mortes"
        deadLabel.font = .systemFont(ofSize: 16)
        deadLabel.textColor = inkColor
        deadSwitch.isOn = prefs.showDead
        deadSwitch.addTarget(self, action: #selector(deadToggled), for: .valueChanged)

        let deadRow = UIStackView(arrangedSubviews: [deadLabel, deadSwitch])
        deadRow.axis = .horizontal
        deadRow.spacing = 10
        deadRow.alignment = .center
        deadLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        // Niveau
        let levelLabel = UILabel()
        levelLabel.text = levelText
        levelLabel.font = .systemFont(ofSize: 15)
        levelLabel.textColor = muteColor

        // Ligne de score courante
        let scoreLineLabel = UILabel()
        scoreLineLabel.text = scoreLine
        scoreLineLabel.font = .systemFont(ofSize: 15)
        scoreLineLabel.textColor = muteColor
        scoreLineLabel.isHidden = scoreLine == nil || !prefs.showScore

        // Statistiques
        let statsLabel = UILabel()
        statsLabel.text = statsText()
        statsLabel.font = .systemFont(ofSize: 15)
        statsLabel.textColor = muteColor
        statsLabel.numberOfLines = 0

        // Bouton Fermer
        let closeButton = UIButton(type: .system)
        closeButton.setTitle("Fermer", for: .normal)
        closeButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        closeButton.backgroundColor = redColor
        closeButton.setTitleColor(.white, for: .normal)
        closeButton.layer.cornerRadius = 8
        closeButton.addTarget(self, action: #selector(close), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [
            title, scoreRow, deadRow, levelLabel, scoreLineLabel, statsLabel, closeButton
        ])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        closeButton.heightAnchor.constraint(equalToConstant: 44).isActive = true
        closeButton.widthAnchor.constraint(equalToConstant: 120).isActive = true

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
        ])
    }

    private func statsText() -> String {
        guard !stats.isEmpty else { return "Aucune partie jouée." }
        let wins = stats.filter { $0.won }.count
        let ties = stats.filter { $0.tie }.count
        var s = "\(stats.count) partie\(stats.count > 1 ? "s" : "") jouée\(stats.count > 1 ? "s" : ""), \(wins) victoire\(wins > 1 ? "s" : "")"
        if ties > 0 {
            s += ", \(ties) égalité\(ties > 1 ? "s" : "")"
        }
        return s + "."
    }

    @objc private func scoreToggled() {
        onToggleScore?(scoreSwitch.isOn)
    }

    @objc private func deadToggled() {
        onToggleDead?(deadSwitch.isOn)
    }

    @objc private func close() {
        dismiss(animated: true)
    }
}
