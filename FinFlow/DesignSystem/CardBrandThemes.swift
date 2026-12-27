import SwiftUI

// MARK: - Brand card palettes

enum CardBrandPattern: Equatable {
    case arcs
    case waves
    case rings
    case bubbles
    case blocks
}

/// Colour and motif of one brand-themed card face. These palettes identify
/// banks and payment apps (ICBC red, CCB blue, WeChat green, Alipay blue …);
/// they are card artwork, not app chrome. The app's own controls never use
/// green.
struct CardBrandPalette: Equatable {
    let top: UInt32
    let bottom: UInt32
    let glow: UInt32
    let accent: UInt32
    let pattern: CardBrandPattern
    let isLight: Bool

    var primaryText: Color {
        isLight ? Color(hex: 0x16202A) : Color(hex: 0xF7FAFF)
    }

    var secondaryText: Color {
        isLight ? Color(hex: 0x3E4C59) : Color(hex: 0xF7FAFF).opacity(0.76)
    }
}

/// Vector card art driven by a palette: diagonal base, a soft bloom in the
/// brand light colour and one geometric motif. No raster assets are needed,
/// so every new brand is a small palette entry.
struct CardBrandArtwork: View {
    let palette: CardBrandPalette

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                LinearGradient(
                    colors: [
                        Color(hex: palette.top),
                        Color(hex: palette.bottom)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                RadialGradient(
                    colors: [
                        Color(hex: palette.glow).opacity(0.58),
                        Color(hex: palette.glow).opacity(0.16),
                        .clear
                    ],
                    center: UnitPoint(x: 0.82, y: 0.16),
                    startRadius: 0,
                    endRadius: max(size.width, size.height) * 0.82
                )

                Canvas { context, canvasSize in
                    drawPattern(in: &context, size: canvasSize)
                }

                LinearGradient(
                    colors: [
                        Color.white.opacity(0.12),
                        Color.clear,
                        Color.black.opacity(0.22)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .clipped()
    }

    private func drawPattern(in context: inout GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height
        let highlight = Color(hex: palette.accent)

        switch palette.pattern {
        case .arcs:
            for index in 0..<7 {
                let radius = w * (0.12 + CGFloat(index) * 0.085)
                let center = CGPoint(x: w * 0.84, y: h * 0.18)
                let rect = CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
                )
                context.stroke(
                    Path(ellipseIn: rect),
                    with: .color(highlight.opacity(index == 0 ? 0.34 : 0.16)),
                    lineWidth: index == 0 ? 1.4 : 1
                )
            }
            var band = Path()
            band.move(to: CGPoint(x: -w * 0.05, y: h * 0.78))
            band.addCurve(
                to: CGPoint(x: w * 1.05, y: h * 0.46),
                control1: CGPoint(x: w * 0.30, y: h * 0.42),
                control2: CGPoint(x: w * 0.66, y: h * 0.98)
            )
            context.stroke(band, with: .color(highlight.opacity(0.16)), lineWidth: h * 0.16)

        case .waves:
            for index in 0..<4 {
                let offset = h * (0.30 + CGFloat(index) * 0.14)
                var path = Path()
                path.move(to: CGPoint(x: -w * 0.05, y: offset))
                path.addCurve(
                    to: CGPoint(x: w * 1.05, y: offset - h * 0.10),
                    control1: CGPoint(x: w * 0.30, y: offset - h * 0.26),
                    control2: CGPoint(x: w * 0.68, y: offset + h * 0.22)
                )
                context.stroke(
                    path,
                    with: .color(highlight.opacity(index % 2 == 0 ? 0.20 : 0.10)),
                    lineWidth: index % 2 == 0 ? h * 0.055 : h * 0.018
                )
            }

        case .rings:
            let center = CGPoint(x: w * 0.78, y: h * 0.44)
            for index in 0..<5 {
                let radius = w * (0.10 + CGFloat(index) * 0.095)
                let rect = CGRect(
                    x: center.x - radius,
                    y: center.y - radius,
                    width: radius * 2,
                    height: radius * 2
                )
                context.stroke(
                    Path(ellipseIn: rect),
                    with: .color(highlight.opacity(0.28 - CGFloat(index) * 0.04)),
                    lineWidth: index == 0 ? 6 : 1.2
                )
            }

        case .bubbles:
            let bubbles: [(CGFloat, CGFloat, CGFloat)] = [
                (0.80, 0.30, 0.20),
                (0.64, 0.52, 0.13),
                (0.90, 0.68, 0.16)
            ]
            for (cx, cy, r) in bubbles {
                let rect = CGRect(
                    x: w * cx - w * r,
                    y: h * cy - w * r,
                    width: w * r * 2,
                    height: w * r * 2
                )
                context.fill(
                    Path(ellipseIn: rect),
                    with: .color(highlight.opacity(0.12))
                )
                context.stroke(Path(ellipseIn: rect), with: .color(highlight.opacity(0.20)), lineWidth: 1.2)
            }

        case .blocks:
            let count = 5
            for index in 0..<count {
                let rect = CGRect(
                    x: w * 0.56 + CGFloat(index) * w * 0.075,
                    y: -h * 0.2,
                    width: w * 0.045,
                    height: h * 1.4
                )
                context.fill(
                    Path(rect),
                    with: .color(highlight.opacity(index % 2 == 0 ? 0.09 : 0.05))
                )
            }
        }
    }
}
