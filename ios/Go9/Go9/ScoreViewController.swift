import UIKit
@preconcurrency import GoEngine

// MARK: - ScoreViewController

/// Écran de résultat de score, miroir du dialog #dScore dans web/index.html.
/// Table Territoire / Prisonniers / Komi / Total, résultat, Accepter / Contester.
final class ScoreViewController: UIViewController {

    var onAccept: (() -> Void)?
    var onDispute: (() -> Void)?

    private let score: TerritoryResult
    private let komi: Double

    init(score: TerritoryResult, komi: Double) {
        self.score = score
        self.komi = komi
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0x1F/255, green: 0x34/255, blue: 0x3C/255, alpha: 1)
        setupUI()
    }

    private func fmt(_ v: Double) -> String {
        String(v).replacingOccurrences(of: ".", with: L10n.current == .french ? "," : ".")
    }

    private func setupUI() {
        let inkColor = UIColor(red: 0xF1/255, green: 0xEC/255, blue: 0xE2/255, alpha: 1)
        let muteColor = UIColor(red: 0xB7/255, green: 0xC2/255, blue: 0xC0/255, alpha: 1)
        let redColor = UIColor(red: 0xE4/255, green: 0x57/255, blue: 0x2E/255, alpha: 1)
        let lineColor = UIColor(red: 0x2E/255, green: 0x49/255, blue: 0x52/255, alpha: 1)
        let bg2Color = UIColor(red: 0x1C/255, green: 0x31/255, blue: 0x39/255, alpha: 1)

        let title = UILabel()
        title.text = L10n.score
        title.font = UIFont(name: "Georgia-Bold", size: 22) ?? .boldSystemFont(ofSize: 22)
        title.textColor = inkColor

        // Table de score
        let grid = UIView()
        grid.translatesAutoresizingMaskIntoConstraints = false

        let headers = ["", L10n.black, L10n.white]
        let rows: [[String]] = [
            [L10n.territory, "\(score.territory[1]?.count ?? 0)", "\(score.territory[2]?.count ?? 0)"],
            [L10n.prisoners, "\(score.prisoners[1])", "\(score.prisoners[2])"],
            [L10n.komi, "0", fmt(komi)],
            [L10n.total, fmt(Double(score.black)), fmt(score.white)]
        ]

        let allRows: [[String]] = [headers] + rows
        var previousLabel: UILabel?
        for (rowIdx, row) in allRows.enumerated() {
            var prev: UILabel?
            for (colIdx, text) in row.enumerated() {
                let label = UILabel()
                label.text = text
                label.font = rowIdx == 0 || colIdx == 0
                    ? .systemFont(ofSize: 15)
                    : .systemFont(ofSize: 15, weight: rowIdx == allRows.count - 1 ? .semibold : .regular)
                label.textColor = rowIdx == 0 || colIdx == 0 ? muteColor : inkColor
                label.textAlignment = colIdx == 0 ? .left : .right
                label.translatesAutoresizingMaskIntoConstraints = false
                grid.addSubview(label)

                NSLayoutConstraint.activate([
                    label.topAnchor.constraint(equalTo: previousLabel?.bottomAnchor ?? grid.topAnchor,
                                               constant: previousLabel == nil ? 0 : 8),
                ])
                if let prev = prev {
                    label.leadingAnchor.constraint(equalTo: prev.trailingAnchor, constant: 16).isActive = true
                } else {
                    label.leadingAnchor.constraint(equalTo: grid.leadingAnchor).isActive = true
                }
                if colIdx == 2 {
                    label.trailingAnchor.constraint(equalTo: grid.trailingAnchor).isActive = true
                }
                if colIdx == 0 {
                    label.widthAnchor.constraint(equalToConstant: 120).isActive = true
                } else {
                    label.widthAnchor.constraint(equalToConstant: 80).isActive = true
                }
                prev = label
            }
            previousLabel = prev
        }

        if let last = previousLabel {
            last.bottomAnchor.constraint(equalTo: grid.bottomAnchor).isActive = true
        }

        // Résultat
        let resultLabel = UILabel()
        let m = abs(score.margin)
        if m == 0 {
            resultLabel.text = L10n.tie
        } else if score.margin > 0 {
            resultLabel.text = L10n.blackWins(by: m)
        } else {
            resultLabel.text = L10n.whiteWins(by: m)
        }
        resultLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        resultLabel.textColor = inkColor
        resultLabel.textAlignment = .center
        resultLabel.numberOfLines = 0

        // Boutons
        let acceptButton = UIButton(type: .system)
        acceptButton.setTitle(L10n.accept, for: .normal)
        acceptButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        acceptButton.backgroundColor = redColor
        acceptButton.setTitleColor(.white, for: .normal)
        acceptButton.layer.cornerRadius = 8
        acceptButton.addTarget(self, action: #selector(accept), for: .touchUpInside)

        let disputeButton = UIButton(type: .system)
        disputeButton.setTitle(L10n.dispute, for: .normal)
        disputeButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        disputeButton.titleLabel?.adjustsFontSizeToFitWidth = true
        disputeButton.titleLabel?.minimumScaleFactor = 0.7
        disputeButton.backgroundColor = bg2Color
        disputeButton.layer.borderWidth = 1
        disputeButton.layer.borderColor = lineColor.cgColor
        disputeButton.setTitleColor(inkColor, for: .normal)
        disputeButton.layer.cornerRadius = 8
        disputeButton.addTarget(self, action: #selector(dispute), for: .touchUpInside)

        let buttonStack = UIStackView(arrangedSubviews: [acceptButton, disputeButton])
        buttonStack.axis = .horizontal
        buttonStack.spacing = 12
        buttonStack.distribution = .fillEqually

        let stack = UIStackView(arrangedSubviews: [title, grid, resultLabel, buttonStack])
        stack.axis = .vertical
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        acceptButton.heightAnchor.constraint(equalToConstant: 44).isActive = true
        disputeButton.heightAnchor.constraint(equalToConstant: 44).isActive = true

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
        ])
    }

    @objc private func accept() {
        dismiss(animated: true) { [weak self] in self?.onAccept?() }
    }

    @objc private func dispute() {
        dismiss(animated: true) { [weak self] in self?.onDispute?() }
    }
}
