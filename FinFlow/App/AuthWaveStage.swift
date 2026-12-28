import SwiftUI

// MARK: - Wave stage

enum AuthWaveVariant {
    case password
    case code
}

private struct AuthWaveLayerSpec {
    let colors: [Color]
    let phase: CGFloat
    let topFraction: CGFloat
    let amplitude: CGFloat
    let tilt: CGFloat
    let thickness: CGFloat
    let verticalFactor: CGFloat
}

/// A ribbon band between two wavy edges. Geometry is in the layer's own rect,
/// so the parent controls the width/tilt and the entrance translation.
private struct AuthWaveRibbonShape: Shape {
    let phase: CGFloat
    let topFraction: CGFloat
    let amplitude: CGFloat
    let tilt: CGFloat
    let thickness: CGFloat

    func path(in rect: CGRect) -> Path {
        let w = max(rect.width, 1)
        let h = max(rect.height, 1)
        func topY(_ x: CGFloat) -> CGFloat {
            let t = min(max(x / w, 0), 1)
            return h * topFraction
                + h * amplitude * CGFloat(sin(Double(t) * 2 * Double.pi * 1.18 + Double(phase)))
                + h * tilt * (t - 0.5)
        }
        var path = Path()
        let step: CGFloat = 8
        var x: CGFloat = -20
        var started = false
        while x <= w + 20 {
            let point = CGPoint(x: x, y: topY(x))
            if started {
                path.addLine(to: point)
            } else {
                path.move(to: point)
                started = true
            }
            x += step
        }
        let bottom = h * thickness
        x = w + 20
        while x >= -20 {
            path.addLine(to: CGPoint(x: x, y: topY(x) + bottom))
            x -= step
        }
        path.closeSubpath()
        return path
    }
}

/// Layered wave bands for one login mode. Bands cascade in one by one from
/// the right (password) or the left (code / register), and slide back out the
/// same side when the other mode takes over.
private struct AuthWaveLayerStack: View {
    let variant: AuthWaveVariant
    let visible: Bool

    private var specs: [AuthWaveLayerSpec] {
        switch variant {
        case .password:
            [
                AuthWaveLayerSpec(colors: [Color(hex: 0x3F5BFF), Color(hex: 0x4F7BFF)], phase: 0.4, topFraction: 0.10, amplitude: 0.075, tilt: -0.16, thickness: 0.30, verticalFactor: 0.00),
                AuthWaveLayerSpec(colors: [Color(hex: 0x36B8FF), Color(hex: 0x5AD9FF)], phase: 1.5, topFraction: 0.10, amplitude: 0.085, tilt: -0.20, thickness: 0.30, verticalFactor: 0.03),
                AuthWaveLayerSpec(colors: [Color(hex: 0x6C7CFF), Color(hex: 0x8C9BFF)], phase: 2.6, topFraction: 0.10, amplitude: 0.0755, tilt: -0.17, thickness: 0.30, verticalFactor: 0.06),
                AuthWaveLayerSpec(colors: [Color(hex: 0xB27CFF), Color(hex: 0xD49CFF)], phase: 3.7, topFraction: 0.10, amplitude: 0.08, tilt: -0.20, thickness: 0.30, verticalFactor: 0.09),
                AuthWaveLayerSpec(colors: [Color(hex: 0xFF8FD8), Color(hex: 0xFFA9E4)], phase: 4.8, topFraction: 0.10, amplitude: 0.075, tilt: -0.16, thickness: 0.28, verticalFactor: 0.12)
            ]
        case .code:
            [
                AuthWaveLayerSpec(colors: [Color(hex: 0x7A6CFF), Color(hex: 0x9B8CFF)], phase: 0.2, topFraction: 0.10, amplitude: 0.075, tilt: 0.18, thickness: 0.30, verticalFactor: 0.00),
                AuthWaveLayerSpec(colors: [Color(hex: 0xD28CFF), Color(hex: 0xE6A8FF)], phase: 1.3, topFraction: 0.10, amplitude: 0.085, tilt: 0.22, thickness: 0.30, verticalFactor: 0.03),
                AuthWaveLayerSpec(colors: [Color(hex: 0x4C8CFF), Color(hex: 0x5FA8FF)], phase: 2.4, topFraction: 0.10, amplitude: 0.0755, tilt: 0.19, thickness: 0.30, verticalFactor: 0.06),
                AuthWaveLayerSpec(colors: [Color(hex: 0x36C6FF), Color(hex: 0x5AD9FF)], phase: 3.5, topFraction: 0.10, amplitude: 0.08, tilt: 0.22, thickness: 0.30, verticalFactor: 0.09),
                AuthWaveLayerSpec(colors: [Color(hex: 0x3F5BFF), Color(hex: 0x4F7BFF)], phase: 4.6, topFraction: 0.10, amplitude: 0.075, tilt: 0.17, thickness: 0.28, verticalFactor: 0.12)
            ]
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack(alignment: .topLeading) {
                ForEach(Array(specs.enumerated()), id: \.offset) { index, spec in
                    AuthWaveRibbonShape(
                        phase: spec.phase,
                        topFraction: spec.topFraction,
                        amplitude: spec.amplitude,
                        tilt: spec.tilt,
                        thickness: spec.thickness
                    )
                    .fill(
                        LinearGradient(
                            colors: spec.colors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: w * 1.28, height: h * 0.50)
                    .offset(
                        x: visible ? baseX(width: w) : hiddenX(width: w),
                        y: h * (-0.02 + spec.verticalFactor) + (visible ? 0 : -h * 0.035)
                    )
                    .opacity(visible ? 1 : 0)
                    .animation(
                        .smooth(duration: 0.95)
                        .delay(Double(index) * (visible ? 0.09 : 0.02)),
                        value: visible
                    )
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func baseX(width: CGFloat) -> CGFloat {
        switch variant {
        case .password: return -width * 0.14
        case .code: return -width * 0.02
        }
    }

    private func hiddenX(width: CGFloat) -> CGFloat {
        switch variant {
        case .password: return width * 1.12
        case .code: return -width * 1.12
        }
    }
}

/// Deep royal-blue base plus two wave stacks (password from the right, code
/// from the left). The parent toggles visibility when the login mode changes,
/// so one set of bands retreats while the other set cascades in.
struct AuthWaveStage: View {
    let passwordVisible: Bool
    let codeVisible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift: CGFloat = 0

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0x243BD8),
                    Color(hex: 0x17258F),
                    Color(hex: 0x070B24)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [
                    Color(hex: 0x4A7BFF).opacity(passwordVisible ? 0.34 : 0.26),
                    Color(hex: 0x9A6CFF).opacity(codeVisible ? 0.23 : 0.12),
                    .clear
                ],
                center: UnitPoint(x: 0.5, y: 0.22),
                startRadius: 0,
                endRadius: 420
            )
            .blendMode(.plusLighter)

            AuthWaveLayerStack(variant: .password, visible: passwordVisible)
            AuthWaveLayerStack(variant: .code, visible: codeVisible)

            // Darkens the lower half so the form stays readable over the color.
            LinearGradient(
                colors: [
                    Color.clear,
                    Color(hex: 0x060A18).opacity(0.62),
                    Color(hex: 0x04060E).opacity(0.94)
                ],
                startPoint: UnitPoint(x: 0.5, y: 0.36),
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
