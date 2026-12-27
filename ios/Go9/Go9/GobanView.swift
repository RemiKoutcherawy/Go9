import UIKit
@preconcurrency import GoEngine

// MARK: - GobanView

/// Vue du goban 9x9, dessinée par Core Graphics.
/// Miroir du render() SVG dans web/app.js : grille, hoshi, pierres avec dégradé,
/// ombre, marqueurs (dernière pierre, pierres mortes, territoire, seki, hint).
///
/// Constantes géométriques reprises du web : M=40 (gridMargin), STEP=55 (gridStep), viewBox 520x520.
final class GobanView: UIView {

    // Géométrie (mêmes valeurs que web/app.js)
    private let gridMargin: CGFloat = 40
    private let gridStep: CGFloat = 55
    private let boardSize: CGFloat = 520
    private let stoneBox: CGFloat = 53

    // Couleurs (mêmes valeurs que index.html / app.js)
    private let woodLight = UIColor(red: 0xE2/255, green: 0xB5/255, blue: 0x65/255, alpha: 1)
    private let woodDark  = UIColor(red: 0xC5/255, green: 0x8E/255, blue: 0x3E/255, alpha: 1)
    private let lineColor = UIColor(red: 0x3D/255, green: 0x2A/255, blue: 0x14/255, alpha: 1)
    private let accentRed = UIColor(red: 0xE4/255, green: 0x57/255, blue: 0x2E/255, alpha: 1)
    private let grainColor = UIColor(red: 0x7A/255, green: 0x4A/255, blue: 0x17/255, alpha: 1)

    // État affiché (poussé par le contrôleur)
    var board: Board?
    var scoring: ScoringInfo?
    var marks: ScoringInfo?
    var showScore: Bool = false
    var showDead: Bool = false
    var hint: Int = 0
    var lastMove: Int = 0

    /// Callback quand l'utilisateur tape une intersection.
    var onTap: ((Int) -> Void)?

    // Grain du bois pré-calculé (même RNG seed=42 que le web)
    private lazy var grainPaths: [(UIBezierPath, CGFloat, CGFloat)] = buildGrain()
    private struct Sprites {
        let pixelScale: CGFloat
        let background: UIImage
        let black: UIImage
        let white: UIImage
    }
    private var sprites: Sprites?
    private func currentSprites(_ scale: CGFloat) -> Sprites {
        let pixelScale = scale * max(1, traitCollection.displayScale)
        if let sprites, sprites.pixelScale == pixelScale { return sprites }
        let made = Sprites(
            pixelScale: pixelScale,
            background: image(boardSize, pixelScale) { ctx in
                self.drawWood(ctx)
                self.drawGrain(ctx)
                self.drawGrid(ctx)
                self.drawHoshi(ctx)
            },
            black: image(stoneBox, pixelScale) { ctx in
                self.drawStone(ctx, at: CGPoint(x: self.stoneBox / 2, y: self.stoneBox / 2), color: 1)
            },
            white: image(stoneBox, pixelScale) { ctx in
                self.drawStone(ctx, at: CGPoint(x: self.stoneBox / 2, y: self.stoneBox / 2), color: 2)
            }
        )
        sprites = made
        return made
    }
    private func image(_ side: CGFloat, _ pixelScale: CGFloat, _ paint: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = pixelScale
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
            .image { paint($0.cgContext) }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        addGestureRecognizer(tap)
    }

    // MARK: - Coordinates

    /// Convertit un point moteur (index) en coordonnées vue.
    private func pointCoord(_ p: Int) -> CGPoint {
        let x = gridMargin + CGFloat(px(p)) * gridStep
        let y = gridMargin + CGFloat(py(p)) * gridStep
        // Mise à l'échelle : le viewBox fait 520, la vue peut être plus petite
        let scale = min(bounds.width, bounds.height) / boardSize
        let offsetX = (bounds.width - boardSize * scale) / 2
        let offsetY = (bounds.height - boardSize * scale) / 2
        return CGPoint(x: offsetX + x * scale, y: offsetY + y * scale)
    }

    /// Convertit une position tactile en point moteur (0 si hors grille).
    private func pointAt(_ location: CGPoint) -> Int {
        let scale = min(bounds.width, bounds.height) / boardSize
        let offsetX = (bounds.width - boardSize * scale) / 2
        let offsetY = (bounds.height - boardSize * scale) / 2
        let x = (location.x - offsetX) / scale
        let y = (location.y - offsetY) / scale
        let gx = Int(round((x - gridMargin) / gridStep))
        let gy = Int(round((y - gridMargin) / gridStep))
        guard gx >= 0, gx < 9, gy >= 0, gy < 9 else { return 0 }
        return pt(gx, gy)
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        let p = pointAt(gesture.location(in: self))
        if p != 0 { onTap?(p) }
    }

    // MARK: - Drawing

    override func draw(_: CGRect) {
        guard let board = board else { return }
        let scale = min(bounds.width, bounds.height) / boardSize
        guard scale > 0 else { return }
        let offsetX = (bounds.width - boardSize * scale) / 2
        let offsetY = (bounds.height - boardSize * scale) / 2
        let sprites = currentSprites(scale)

        let ctx = UIGraphicsGetCurrentContext()!
        ctx.saveGState()
        ctx.translateBy(x: offsetX, y: offsetY)
        ctx.scaleBy(x: scale, y: scale)

        sprites.background.draw(in: CGRect(x: 0, y: 0, width: boardSize, height: boardSize))

        let sc = scoring ?? marks
        let showDeadMark = (scoring != nil) || showDead
        let showScoreMark = (scoring != nil) || showScore

        drawStones(ctx, board, sc, showDeadMark, sprites)
        if showScoreMark, let sc = sc {
            drawSeki(ctx, sc)
            drawTerritory(ctx, sc)
        }
        drawLastMove(ctx, board)
        if hint != 0 { drawHint(ctx, hint) }

        ctx.restoreGState()
    }

    private func drawWood(_ ctx: CGContext) {
        let rect = CGRect(x: 0, y: 0, width: boardSize, height: boardSize)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 8)
        ctx.saveGState()
        path.addClip()
        let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [woodLight.cgColor, woodDark.cgColor] as CFArray,
            locations: [0, 1]
        )!
        ctx.drawLinearGradient(gradient,
                               start: CGPoint(x: 0, y: 0),
                               end: CGPoint(x: boardSize, y: boardSize),
                               options: [])
        ctx.restoreGState()
    }

    private func drawGrain(_ ctx: CGContext) {
        ctx.saveGState()
        ctx.setStrokeColor(grainColor.cgColor)
        for (path, opacity, width) in grainPaths {
            ctx.setAlpha(opacity)
            ctx.setLineWidth(width)
            ctx.addPath(path.cgPath)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private func buildGrain() -> [(UIBezierPath, CGFloat, CGFloat)] {
        // Même algorithme que grain dans web/app.js : RNG seed=42, 26 lignes sinusoïdales.
        let rng = makeRng(42)
        var result: [(UIBezierPath, CGFloat, CGFloat)] = []
        for _ in 0..<26 {
            let y = CGFloat(rng() * 520)
            let a = CGFloat(6 + rng() * 14)
            let f = CGFloat(0.006 + rng() * 0.01)
            let ph = CGFloat(rng() * 6)
            let opacity = CGFloat(0.06 + rng() * 0.1)
            let width = CGFloat(1 + rng() * 3)
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 0, y: y))
            var x: CGFloat = 20
            while x <= 520 {
                let yy = y + a * sin(x * f + ph)
                path.addLine(to: CGPoint(x: x, y: yy))
                x += 20
            }
            result.append((path, opacity, width))
        }
        return result
    }

    private func drawGrid(_ ctx: CGContext) {
        ctx.setStrokeColor(lineColor.cgColor)
        for i in 0..<9 {
            let a = gridMargin + CGFloat(i) * gridStep
            ctx.setLineWidth(i % 8 == 0 ? 2 : 1.2)
            ctx.move(to: CGPoint(x: gridMargin, y: a))
            ctx.addLine(to: CGPoint(x: gridMargin + 8 * gridStep, y: a))
            ctx.move(to: CGPoint(x: a, y: gridMargin))
            ctx.addLine(to: CGPoint(x: a, y: gridMargin + 8 * gridStep))
        }
        ctx.strokePath()
    }

    private func drawHoshi(_ ctx: CGContext) {
        ctx.setFillColor(lineColor.cgColor)
        for (x, y) in [(2,2), (6,2), (4,4), (2,6), (6,6)] {
            let cx = gridMargin + CGFloat(x) * gridStep
            let cy = gridMargin + CGFloat(y) * gridStep
            ctx.fillEllipse(in: CGRect(x: cx - 4, y: cy - 4, width: 8, height: 8))
        }
    }

    private func drawStones(_ ctx: CGContext, _ board: Board,
                            _ sc: ScoringInfo?, _ showDead: Bool, _ sprites: Sprites) {
        for p in boardPoints {
            let v = board.c[p]
            guard v == 1 || v == 2 else { continue }
            let coord = CGPoint(x: gridMargin + CGFloat(px(p)) * gridStep, y: gridMargin + CGFloat(py(p)) * gridStep)
            let dead = showDead && sc?.dead.contains(p) == true
            let alpha: CGFloat = dead ? 0.45 : 1.0

            // Ombre portée
            ctx.setAlpha(alpha * 0.3)
            ctx.setFillColor(UIColor.black.cgColor)
            ctx.fillEllipse(in: CGRect(x: coord.x + 3 - 25, y: coord.y + 4 - 24,
                                        width: 50, height: 48))

            // Pierre avec dégradé radial
            ctx.setAlpha(1)
            let stone = v == 1 ? sprites.black : sprites.white
            stone.draw(
                in: CGRect(x: coord.x - stoneBox / 2, y: coord.y - stoneBox / 2, width: stoneBox, height: stoneBox),
                blendMode: .normal, alpha: alpha)

            // Croix rouge sur les pierres mortes probables
            if dead {
                ctx.setAlpha(1)
                ctx.setStrokeColor(accentRed.cgColor)
                ctx.setLineWidth(4)
                ctx.setLineCap(.round)
                ctx.move(to: CGPoint(x: coord.x - 10, y: coord.y - 10))
                ctx.addLine(to: CGPoint(x: coord.x + 10, y: coord.y + 10))
                ctx.move(to: CGPoint(x: coord.x + 10, y: coord.y - 10))
                ctx.addLine(to: CGPoint(x: coord.x - 10, y: coord.y + 10))
                ctx.strokePath()
            }
        }
        ctx.setAlpha(1)
    }

    private func drawStone(_ ctx: CGContext, at coord: CGPoint, color: UInt8) {
        let r: CGFloat = 25.5
        let rect = CGRect(x: coord.x - r, y: coord.y - r, width: r * 2, height: r * 2)
        let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: color == 1
                ? [UIColor(red: 0x70/255, green: 0x70/255, blue: 0x70/255, alpha: 1).cgColor,
                   UIColor(red: 0x26/255, green: 0x26/255, blue: 0x26/255, alpha: 1).cgColor,
                   UIColor(red: 0x05/255, green: 0x05/255, blue: 0x05/255, alpha: 1).cgColor] as CFArray
                : [UIColor.white.cgColor,
                   UIColor(red: 0xEC/255, green: 0xE7/255, blue: 0xDC/255, alpha: 1).cgColor,
                   UIColor(red: 0xB9/255, green: 0xB2/255, blue: 0xA3/255, alpha: 1).cgColor] as CFArray,
            locations: color == 1 ? [0, 0.5, 1] : [0, 0.6, 1]
        )!
        ctx.saveGState()
        ctx.addEllipse(in: rect)
        ctx.clip()
        // Centre du dégradé radial décalé (cx=.35, cy=.3 comme le SVG)
        let center = CGPoint(x: coord.x - r * 0.3, y: coord.y - r * 0.4)
        ctx.drawRadialGradient(gradient,
                               startCenter: center, startRadius: 0,
                               endCenter: coord, endRadius: r * 1.2,
                               options: [])
        ctx.restoreGState()
    }

    private func drawSeki(_ ctx: CGContext, _ sc: ScoringInfo) {
        ctx.setStrokeColor(accentRed.cgColor)
        ctx.setLineWidth(2.5)
        for p in sc.score.seki {
            let coord = CGPoint(x: gridMargin + CGFloat(px(p)) * gridStep, y: gridMargin + CGFloat(py(p)) * gridStep)
            ctx.strokeEllipse(in: CGRect(x: coord.x - 6, y: coord.y - 6, width: 12, height: 12))
        }
    }

    private func drawTerritory(_ ctx: CGContext, _ sc: ScoringInfo) {
        for col: UInt8 in [1, 2] {
            guard let points = sc.score.territory[col] else { continue }
            ctx.setFillColor(col == 1
                ? UIColor(red: 0x11/255, green: 0x11/255, blue: 0x11/255, alpha: 1).cgColor
                : UIColor.white.cgColor)
            ctx.setStrokeColor(lineColor.cgColor)
            ctx.setLineWidth(1)
            for p in points {
                let coord = CGPoint(x: gridMargin + CGFloat(px(p)) * gridStep, y: gridMargin + CGFloat(py(p)) * gridStep)
                let rect = CGRect(x: coord.x - 9, y: coord.y - 9, width: 18, height: 18)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 2)
                ctx.addPath(path.cgPath)
                ctx.drawPath(using: .fillStroke)
            }
        }
    }

    private func drawLastMove(_ ctx: CGContext, _ board: Board) {
        guard board.last > 0, board.c[board.last] == 1 || board.c[board.last] == 2 else { return }
        let coord = CGPoint(x: gridMargin + CGFloat(px(board.last)) * gridStep,
                            y: gridMargin + CGFloat(py(board.last)) * gridStep)
        ctx.setFillColor(accentRed.cgColor)
        ctx.fillEllipse(in: CGRect(x: coord.x - 8, y: coord.y - 8, width: 16, height: 16))
    }

    private func drawHint(_ ctx: CGContext, _ p: Int) {
        let coord = CGPoint(x: gridMargin + CGFloat(px(p)) * gridStep, y: gridMargin + CGFloat(py(p)) * gridStep)
        ctx.setStrokeColor(accentRed.cgColor)
        ctx.setLineWidth(4)
        let dashPattern: [CGFloat] = [6, 5]
        ctx.setLineDash(phase: 0, lengths: dashPattern)
        ctx.strokeEllipse(in: CGRect(x: coord.x - 22, y: coord.y - 22, width: 44, height: 44))
        ctx.setLineDash(phase: 0, lengths: [])
    }

    // MARK: - Layout

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
    }
}
