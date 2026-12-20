import UIKit

/// Écran « À propos » : version de l'app, règles utilisées et licence du réseau KataGo.
final class AboutViewController: UIViewController {
    private let textView = UITextView()

    /// L'écran dans sa barre de navigation, prêt à être présenté.
    static func embedded() -> UINavigationController {
        UINavigationController(rootViewController: AboutViewController())
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "À propos"
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Fermer",
            primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })

        textView.isEditable = false
        textView.alwaysBounceVertical = true
        textView.adjustsFontForContentSizeCategory = true
        textView.textContainerInset = UIEdgeInsets(top: 20, left: 16, bottom: 20, right: 16)
        textView.attributedText = content()
        textView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(textView)
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.topAnchor),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            textView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
        ])
    }

    private func content() -> NSAttributedString {
        // Nom et version lus dans l'app : rien à modifier ici si elle change de nom
        let info = Bundle.main.infoDictionary ?? [:]
        let name = info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? ""
        let version = info["CFBundleShortVersionString"] as? String ?? ""
        let license = Bundle.main.url(forResource: "KataGo-LICENSE", withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        assert(license != nil, "KataGo-LICENSE.txt doit être distribué avec le réseau")

        let text = NSMutableAttributedString()
        func add(_ string: String, _ style: UIFont.TextStyle, _ color: UIColor = .label, after: CGFloat = 8) {
            let paragraph = NSMutableParagraphStyle()
            paragraph.paragraphSpacing = after
            text.append(NSAttributedString(string: string + "\n", attributes: [
                .font: UIFont.preferredFont(forTextStyle: style),
                .foregroundColor: color,
                .paragraphStyle: paragraph,
            ]))
        }
        add(name, .title1, after: 2)
        add("Version \(version)", .subheadline, .secondaryLabel, after: 24)

        add("Le jeu", .headline)
        add("Go 9×9 contre l'ordinateur. Vous jouez Noir, et le handicap s'ajuste après chaque partie.", .body)
        add("Le score compte le territoire et les prisonniers (règles japonaises). Quand les deux joueurs passent, "
            + "les pierres mortes sont repérées et retirées toutes seules : elles apparaissent en transparence. "
            + "Si vous n'êtes pas d'accord, touchez Annuler pour reprendre la partie et les capturer.", .body)
        add("Pendant la partie, « Score » est une estimation du résultat final, komi compris : +3 veut dire que vous menez de 3 points. "
            + "« Suggérer » propose le coup que l'ordinateur jouerait à votre place.", .body)
        add("Quand un coup met des pierres en atari, c'est-à-dire avec une seule liberté, elles sont cerclées de rouge.", .body)
        add("Deux aides se trouvent dans le menu Options : « Montrer les territoires » marque d'un carré de sa couleur "
            + "les intersections qui reviennent à chaque camp, et « Montrer les pierres mortes » les pierres presque sûrement perdues. "
            + "Ce sont des estimations : elles changent au fil des coups.", .body, after: 24)

        add("L'ordinateur", .headline)
        add("Un réseau de neurones 9×9 du projet KataGo, converti pour Core ML, estime le score et les territoires, compte les points et joue contre vous. "
            + "Tout se passe sur votre appareil. Cette app n'est pas affiliée à KataGo.", .body, after: 24)

        add("Licence du réseau", .headline)
        add((license ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n\n", with: "\n"), .footnote, .secondaryLabel)
        return text
    }
}
