import UIKit

/// Dessine le goban et transmet les touchers sous forme d'indice d'intersection.
final class BoardView: UIView {
    var board = GoBoard() { didSet { setNeedsDisplay() } }
    var score: FinalScore? { didSet { setNeedsDisplay() } }   // en fin de partie : territoires et pierres mortes
    var hints: [Int: Stone] = [:] { didSet { setNeedsDisplay() } }   // pendant la partie : à qui revient l'intersection
    var ataris: Set<Int> = [] { didSet { setNeedsDisplay() } }       // pierres à cercler de rouge
    var suggestion: Int? { didSet { setNeedsDisplay() } }            // coup proposé au joueur (Noir)
    var onTap: ((Int) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentMode = .redraw
        layer.cornerRadius = 6
        clipsToBounds = true
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap(_:))))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non utilisé") }

    private var cell: CGFloat { min(bounds.width, bounds.height) / CGFloat(board.size) }

    private func point(_ x: Int, _ y: Int) -> CGPoint {
        CGPoint(x: (CGFloat(x) + 0.5) * cell, y: (CGFloat(y) + 0.5) * cell)
    }

    /// Planche de bois, dessinée une fois pour toutes puis étirée à la taille du goban.
    private static let wood: UIImage = {
        let side: CGFloat = 400
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            let ctx = context.cgContext
            var rng = SystemRandomNumberGenerator()
            func random(_ range: ClosedRange<CGFloat>) -> CGFloat { .random(in: range, using: &rng) }
            ctx.setFillColor(UIColor(red: 0.89, green: 0.70, blue: 0.40, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))

            // Veines presque verticales : elles ondulent ensemble, comme dans une vraie planche
            func vein(_ x: CGFloat, width: CGFloat, color: UIColor) {
                ctx.move(to: CGPoint(x: x + sway(x, 0), y: 0))
                for y in stride(from: CGFloat(10), through: side, by: 10) {
                    ctx.addLine(to: CGPoint(x: x + sway(x, y), y: y))
                }
                ctx.setLineWidth(width)
                ctx.setStrokeColor(color.cgColor)
                ctx.strokePath()
            }
            func sway(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
                7 * sin(y / 130 + x / 210) + 2.5 * sin(y / 47 + x / 60)
            }
            let dark = UIColor(red: 0.55, green: 0.31, blue: 0.10, alpha: 1)
            let light = UIColor(red: 1, green: 0.88, blue: 0.62, alpha: 1)
            for _ in 0..<26 {                        // larges bandes claires et foncées
                vein(random(-15...side + 15), width: random(8...26),
                     color: (Bool.random(using: &rng) ? dark : light).withAlphaComponent(random(0.03...0.09)))
            }
            var x: CGFloat = -15
            while x < side + 15 {                    // cernes fins
                vein(x, width: random(0.5...1.6), color: dark.withAlphaComponent(random(0.08...0.34)))
                x += random(2...8)
            }
            ctx.setLineWidth(0.6)
            for _ in 0..<1500 {                      // pores du bois
                let p = CGPoint(x: random(0...side), y: random(0...side))
                ctx.move(to: p)
                ctx.addLine(to: CGPoint(x: p.x, y: p.y + random(3...11)))
                ctx.setStrokeColor(dark.withAlphaComponent(random(0.06...0.2)).cgColor)
                ctx.strokePath()
            }
        }
    }()

    /// Pierre bombée en verre : dégradé, reflet de fenêtre en haut à gauche, lueur en bas à droite.
    private func drawStone(_ stone: Stone, at p: CGPoint, radius r: CGFloat, in ctx: CGContext) {
        func glow(_ colors: [(CGFloat, CGFloat)], at center: CGPoint, radius: CGFloat) {
            let colors = colors.map { UIColor(white: $0.0, alpha: $0.1).cgColor } as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: nil) else { return }
            ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius,
                                   options: .drawsAfterEndLocation)
        }
        let isBlack = stone == .black
        let disc = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
        let upperLeft = CGPoint(x: p.x - 0.35 * r, y: p.y - 0.4 * r)
        let lowerRight = CGPoint(x: p.x + 0.45 * r, y: p.y + 0.5 * r)
        ctx.saveGState()
        ctx.addEllipse(in: disc)
        ctx.clip()
        glow(isBlack ? [(0.36, 1), (0.10, 1), (0.02, 1)] : [(1, 1), (0.95, 1), (0.70, 1)], at: upperLeft, radius: 1.6 * r)
        glow(isBlack ? [(1, 0.22), (1, 0)] : [(1, 0.75), (1, 0)], at: lowerRight, radius: 0.6 * r)
        // Reflet : une ellipse penchée, nette en haut et fondue vers le centre
        ctx.translateBy(x: p.x - 0.36 * r, y: p.y - 0.46 * r)
        ctx.rotate(by: -.pi / 5)
        ctx.scaleBy(x: 1, y: 0.55)
        glow([(1, isBlack ? 0.85 : 1), (1, isBlack ? 0.35 : 0.8), (1, 0)], at: .zero, radius: 0.42 * r)
        ctx.restoreGState()
        ctx.setStrokeColor(UIColor(white: isBlack ? 0 : 0.45, alpha: 1).cgColor)
        ctx.setLineWidth(0.5)
        ctx.strokeEllipse(in: disc)
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let n = board.size, c = cell
        Self.wood.draw(in: bounds)

        // Lignes
        ctx.setStrokeColor(UIColor.black.cgColor)
        ctx.setLineWidth(1)
        for k in 0..<n {
            ctx.move(to: point(k, 0)); ctx.addLine(to: point(k, n - 1))
            ctx.move(to: point(0, k)); ctx.addLine(to: point(n - 1, k))
        }
        ctx.strokePath()

        // Hoshi
        let lo = n >= 13 ? 3 : 2, hi = n - 1 - lo
        ctx.setFillColor(UIColor.black.cgColor)
        for (x, y) in [(lo, lo), (hi, lo), (lo, hi), (hi, hi), (n / 2, n / 2)] {
            let p = point(x, y)
            ctx.fillEllipse(in: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6))
        }

        // Pierres : toutes les ombres d'abord, pour qu'aucune ne tombe sur une pierre voisine
        let r = c * 0.47
        let stones = board.cells.indices.filter { board.cells[$0] != .empty }
        let dead = score?.dead ?? []
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: c * 0.05, height: c * 0.08), blur: c * 0.12,
                      color: UIColor.black.withAlphaComponent(0.55).cgColor)
        ctx.setFillColor(UIColor.black.cgColor)
        for i in stones where !dead.contains(i) {
            let p = point(i % n, i / n), d = r * 0.97
            ctx.fillEllipse(in: CGRect(x: p.x - d, y: p.y - d, width: 2 * d, height: 2 * d))
        }
        ctx.restoreGState()
        for i in stones {
            ctx.saveGState()
            ctx.setAlpha(dead.contains(i) ? 0.4 : 1)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)           // transparence d'ensemble, reflets compris
            drawStone(board.cells[i], at: point(i % n, i / n), radius: r, in: ctx)
            ctx.endTransparencyLayer()
            ctx.restoreGState()
        }

        // Pierres en atari : un cercle rouge
        ctx.setStrokeColor(UIColor.systemRed.cgColor)
        ctx.setLineWidth(c * 0.1)
        for i in ataris {
            let p = point(i % n, i / n), d = c * 0.41
            ctx.strokeEllipse(in: CGRect(x: p.x - d, y: p.y - d, width: 2 * d, height: 2 * d))
        }
        ctx.setLineWidth(1)

        // Territoires et pierres mortes : un petit carré de la couleur du propriétaire
        func mark(_ i: Int, _ owner: Stone) {
            guard owner != .empty else { return }
            let d = c * (i == board.lastMove ? 0.22 : 0.14)      // déborde de la marque rouge du dernier coup
            let p = point(i % n, i / n), square = CGRect(x: p.x - d, y: p.y - d, width: 2 * d, height: 2 * d)
            ctx.setFillColor((owner == .black ? UIColor.black : UIColor.white).cgColor)
            ctx.fill(square)
            ctx.setStrokeColor(UIColor.black.cgColor)
            ctx.stroke(square)
        }
        if let score {
            for i in score.territory.indices {
                mark(i, score.dead.contains(i) ? board.cells[i].opponent : score.territory[i])
            }
        } else {
            for (i, owner) in hints { mark(i, owner) }
        }

        // Coup suggéré : une pierre noire transparente cerclée de bleu
        if let i = suggestion {
            let p = point(i % n, i / n), d = c * 0.41
            let disc = CGRect(x: p.x - d, y: p.y - d, width: 2 * d, height: 2 * d)
            ctx.setFillColor(UIColor.black.withAlphaComponent(0.35).cgColor)
            ctx.fillEllipse(in: disc)
            ctx.setStrokeColor(UIColor.systemBlue.cgColor)
            ctx.setLineWidth(c * 0.1)
            ctx.strokeEllipse(in: disc)
        }

        // Marque du dernier coup
        if let m = board.lastMove {
            let p = point(m % n, m / n), d = c * 0.15
            ctx.setFillColor(UIColor.systemRed.cgColor)
            ctx.fillEllipse(in: CGRect(x: p.x - d, y: p.y - d, width: 2 * d, height: 2 * d))
        }
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        let p = gesture.location(in: self)
        let x = Int(p.x / cell), y = Int(p.y / cell)
        guard (0..<board.size).contains(x), (0..<board.size).contains(y) else { return }
        onTap?(board.index(x, y))
    }
}
