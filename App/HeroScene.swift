import SwiftUI
import RootwalkCore

/// The street at night with the walker on top and roots growing underground
/// toward today's vault. Drawn in a 360 × 210 space and scaled to fit.
struct HeroScene: View {
    let steps: Int
    let vault: VaultState
    let code: [Int]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let aspect: CGFloat = 360 / 210

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            Canvas { ctx, size in
                let scale = size.width / 360
                ctx.scaleBy(x: scale, y: scale)
                draw(&ctx, time: timeline.date.timeIntervalSinceReferenceDate)
            }
        }
        .aspectRatio(HeroScene.aspect, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("Your walker on the street. Roots grow underground toward today's vault as you walk.")
    }

    private static let roots: [Path] = [
        curve((180, 68), (180, 100), (150, 110), (140, 135), (130, 160), (170, 170), (180, 178)),
        curve((180, 68), (200, 92), (230, 98), (236, 128), (242, 158), (200, 166), (188, 180)),
        curve((180, 68), (160, 80), (110, 80), (92, 110), (74, 140), (120, 160), (165, 184)),
    ]

    private static let nodes: [CGPoint] = [
        CGPoint(x: 140, y: 135), CGPoint(x: 236, y: 128), CGPoint(x: 92, y: 110), CGPoint(x: 160, y: 160),
        CGPoint(x: 214, y: 155), CGPoint(x: 118, y: 150), CGPoint(x: 200, y: 100), CGPoint(x: 150, y: 96),
    ]

    private static func curve(
        _ a: (CGFloat, CGFloat), _ c1: (CGFloat, CGFloat), _ c2: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat),
        _ c3: (CGFloat, CGFloat), _ c4: (CGFloat, CGFloat), _ e: (CGFloat, CGFloat)
    ) -> Path {
        Path { p in
            p.move(to: CGPoint(x: a.0, y: a.1))
            p.addCurve(to: CGPoint(x: b.0, y: b.1), control1: CGPoint(x: c1.0, y: c1.1), control2: CGPoint(x: c2.0, y: c2.1))
            p.addCurve(to: CGPoint(x: e.0, y: e.1), control1: CGPoint(x: c3.0, y: c3.1), control2: CGPoint(x: c4.0, y: c4.1))
        }
    }

    private func draw(_ ctx: inout GraphicsContext, time: Double) {
        // Sky and soil
        ctx.fill(Path(CGRect(x: 0, y: 0, width: 360, height: 210)), with: .color(Theme.bg))
        ctx.fill(Path(CGRect(x: 0, y: 0, width: 360, height: 66)), with: .color(Theme.sky))
        for (x, y) in [(30, 14), (90, 30), (150, 10), (230, 24), (300, 12), (340, 38)] as [(CGFloat, CGFloat)] {
            ctx.fill(Path(ellipseIn: CGRect(x: x - 1, y: y - 1, width: 2, height: 2)), with: .color(Theme.ink.opacity(0.55)))
        }
        for r in [CGRect(x: 8, y: 26, width: 34, height: 40), CGRect(x: 46, y: 38, width: 22, height: 28),
                  CGRect(x: 250, y: 20, width: 30, height: 46), CGRect(x: 284, y: 34, width: 26, height: 32),
                  CGRect(x: 314, y: 28, width: 40, height: 38)] {
            ctx.fill(Path(r), with: .color(Theme.building))
        }
        for (x, y) in [(14, 34), (28, 46), (258, 30), (268, 44), (322, 38), (336, 50)] as [(CGFloat, CGFloat)] {
            ctx.fill(Path(CGRect(x: x, y: y, width: 4, height: 4)), with: .color(Theme.gold.opacity(0.7)))
        }
        ctx.fill(Path(CGRect(x: 0, y: 65, width: 360, height: 3)), with: .color(Theme.ground))

        // Roots: grey tracks, then the grown part in green
        let grown = min(1, Double(steps) / Double(Rules.rootGoalSteps))
        for (i, path) in HeroScene.roots.enumerated() {
            ctx.stroke(path, with: .color(Theme.raised), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            let reach = min(1, grown * (1 + Double(i) * 0.15))
            if reach > 0 {
                ctx.stroke(
                    path.trimmedPath(from: 0, to: reach),
                    with: .color(Theme.root.opacity(1 - Double(i) * 0.2)),
                    style: StrokeStyle(lineWidth: 4 - CGFloat(i) * 0.8, lineCap: .round)
                )
            }
        }

        // One node lights up per guess
        for (i, pt) in HeroScene.nodes.enumerated() {
            let guess = i < vault.guesses.count ? vault.guesses[i] : nil
            let r: CGFloat = guess == nil ? 3.5 : 5
            let fill: Color
            if let g = guess {
                fill = score(code: code, guess: g).isSolved ? Theme.root : Theme.rootDim
            } else {
                fill = Theme.raised
            }
            let dot = Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
            ctx.fill(dot, with: .color(fill))
            ctx.stroke(dot, with: .color(Theme.line), lineWidth: 1)
        }

        // The vault
        let vaultBox = Path(roundedRect: CGRect(x: 158, y: 176, width: 44, height: 28), cornerRadius: 6)
        let vaultFill: Color = vault.status == .won ? Theme.root : vault.status == .lost ? Theme.hot : Theme.raised
        ctx.fill(vaultBox, with: .color(vaultFill))
        ctx.stroke(vaultBox, with: .color(Theme.root), lineWidth: 2)
        ctx.stroke(Path(ellipseIn: CGRect(x: 174, y: 184, width: 12, height: 12)), with: .color(Theme.root), lineWidth: 2)
        ctx.fill(Path(CGRect(x: 178.5, y: 189, width: 3, height: 7)), with: .color(Theme.root))

        // The walker moves along the street as steps add up, and bobs
        var w = ctx
        let x = 40 + CGFloat((steps / 25) % 280)
        let bob = reduceMotion ? 0 : CGFloat(sin(time * 7)) * 1.2
        w.translateBy(x: x, y: bob)
        w.fill(Path(ellipseIn: CGRect(x: -6, y: 32, width: 12, height: 12)), with: .color(Theme.ink))
        w.fill(Path { p in
            p.move(to: CGPoint(x: -7, y: 44))
            p.addQuadCurve(to: CGPoint(x: 7, y: 44), control: CGPoint(x: 0, y: 28))
            p.closeSubpath()
        }, with: .color(Theme.root))
        w.fill(Path { p in
            p.move(to: CGPoint(x: -6, y: 44))
            p.addLine(to: CGPoint(x: 6, y: 44))
            p.addLine(to: CGPoint(x: 8, y: 56))
            p.addLine(to: CGPoint(x: -8, y: 56))
            p.closeSubpath()
        }, with: .color(Theme.root))
        w.stroke(Path { p in
            p.move(to: CGPoint(x: -4, y: 56)); p.addLine(to: CGPoint(x: -7, y: 65))
            p.move(to: CGPoint(x: 4, y: 56)); p.addLine(to: CGPoint(x: 7, y: 65))
        }, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        w.fill(Path(roundedRect: CGRect(x: 5, y: 46, width: 5, height: 8), cornerRadius: 1.5), with: .color(Theme.gold))
    }
}
