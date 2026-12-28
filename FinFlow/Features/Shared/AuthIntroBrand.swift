import SwiftUI

// MARK: - Split mark

/// Splits the FinFlow mark into two curved halves that fly in from opposite
/// sides and lock together into the full mark. The two masks partition the
/// same image along one cubic seam, so at rest the result is pixel-identical
/// to the normal `FinFlowMark` asset.
private struct FinFlowMarkPartShape: Shape {
    let isTop: Bool

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let rightY = h * 0.46
        let leftY = h * 0.62
        let c1 = CGPoint(x: w * 0.65, y: h * 0.44)
        let c2 = CGPoint(x: w * 0.32, y: h * 0.68)
        var path = Path()
        if isTop {
            path.move(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: w, y: 0))
            path.addLine(to: CGPoint(x: w, y: rightY))
            path.addCurve(to: CGPoint(x: 0, y: leftY), control1: c1, control2: c2)
            path.closeSubpath()
        } else {
            path.move(to: CGPoint(x: 0, y: leftY))
            path.addCurve(to: CGPoint(x: w, y: rightY), control1: c2, control2: c1)
            path.addLine(to: CGPoint(x: w, y: h))
            path.addLine(to: CGPoint(x: 0, y: h))
            path.closeSubpath()
        }
        return path
    }
}

struct FinFlowSplitMark: View {
    var size: CGFloat
    var assembled: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            part(isTop: true)
                .offset(
                    x: assembled || reduceMotion ? 0 : -size * 1.45,
                    y: assembled || reduceMotion ? 0 : size * 0.28
                )
                .rotationEffect(.degrees(assembled || reduceMotion ? 0 : -34))
                .opacity(assembled || reduceMotion ? 1 : 0)

            part(isTop: false)
                .offset(
                    x: assembled || reduceMotion ? 0 : size * 1.45,
                    y: assembled || reduceMotion ? 0 : -size * 0.24
                )
                .rotationEffect(.degrees(assembled || reduceMotion ? 0 : 30))
                .opacity(assembled || reduceMotion ? 1 : 0)
        }
        .frame(width: size, height: size)
        .animation(
            reduceMotion ? nil : .smooth(duration: 0.82),
            value: assembled
        )
        .accessibilityHidden(true)
    }

    private func part(isTop: Bool) -> some View {
        Image("FinFlowMark")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .mask(FinFlowMarkPartShape(isTop: isTop))
            .shadow(color: Color(hex: 0x5E9EFF).opacity(0.28), radius: size * 0.12)
    }
}

// MARK: - Streaming wordmark

/// The wordmark reveals from left to right like a stream, then stays beside
/// the mark as the lockup docks to the top-left.
struct StreamingWordmark: View {
    var text: String = "FinFlow"
    var fontSize: CGFloat
    var progress: CGFloat

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .semibold))
            .tracking(-fontSize * 0.025)
            .foregroundStyle(.white)
            .shadow(color: Color(hex: 0x7FB6FF).opacity(0.24), radius: fontSize * 0.4)
            .fixedSize()
            .mask(alignment: .leading) {
                GeometryReader { proxy in
                    let p = min(max(progress, 0), 1)
                    Rectangle()
                        .fill(.white)
                        .frame(width: proxy.size.width * p, height: proxy.size.height, alignment: .leading)
                }
            }
            .accessibilityHidden(true)
    }
}
