import SwiftUI

// MARK: - Wave stage

enum AuthWaveVariant {
    case password
    case code
}

private struct AuthWaveLayerSpec {
    let colors: [Color]
    let phase: CGFloat
    let baseFraction: CGFloat
    let amplitude: CGFloat
    let tilt: CGFloat
    let thickness: CGFloat
}

/// Ribbon between two wavy edges. The stage owns one of these per colour band;
/// together they form a single cohesive color sheet.
private struct AuthWaveRibbonShape: Shape {
    let phase: CGFloat
    let baseFraction: CGFloat
    let amplitude: CGFloat
    let tilt: CGFloat
    let thickness: CGFloat

    func path(in rect: CGRect) -> Path {
        let w = max(rect.width, 1)
        let h = max(rect.height, 1)
        func topY(_ x: CGFloat) -> CGFloat {
            let t = min(max(x / w, 0), 1)
            return h * baseFraction
                + h * amplitude * CGFloat(sin(Double(t) * 2 * Double.pi * 1.05 + Double(phase)))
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

/// One complete wave sheet. Its layers are composed once and the whole sheet
/// moves up as a single block, so nothing floats in from the sides and the
/// layout never looks like loose ribbons.
private struct AuthWaveSheet: View {
    let variant: AuthWaveVariant

    private var specs: [AuthWaveLayerSpec] {
        switch variant {
        case .password:
            [
                AuthWaveLayerSpec(colors: [Color(hex: 0x2B4BFF), Color(hex: 0x4F7BFF)], phase: 0.5, baseFraction: 0.02, amplitude: 0.055, tilt: -0.10, thickness: 0.50),
                AuthWaveLayerSpec(colors: [Color(hex: 0x38B6FF), Color(hex: 0x5AD9FF)], phase: 1.6, baseFraction: 0.16, amplitude: 0.065, tilt: -0.12, thickness: 0.36),
                AuthWaveLayerSpec(colors: [Color(hex: 0x6C7CFF), Color(hex: 0x8C9BFF)], phase: 2.7, baseFraction: 0.30, amplitude: 0.060, tilt: -0.11, thickness: 0.30),
                AuthWaveLayerSpec(colors: [Color(hex: 0xB27CFF), Color(hex: 0xD49CFF)], phase: 3.8, baseFraction: 0.43, amplitude: 0.055, tilt: -0.12, thickness: 0.25),
                AuthWaveLayerSpec(colors: [Color(hex: 0xFF8FD8), Color(hex: 0xFFB2E8)], phase: 4.9, baseFraction: 0.56, amplitude: 0.045, tilt: -0.10, thickness: 0.16)
            ]
        case .code:
            [
                AuthWaveLayerSpec(colors: [Color(hex: 0x3A3BFF), Color(hex: 0x6C6CFF)], phase: 0.3, baseFraction: 0.02, amplitude: 0.055, tilt: 0.10, thickness: 0.50),
                AuthWaveLayerSpec(colors: [Color(hex: 0x7A6CFF), Color(hex: 0x9B8CFF)], phase: 1.4, baseFraction: 0.16, amplitude: 0.065, tilt: 0.12, thickness: 0.36),
                AuthWaveLayerSpec(colors: [Color(hex: 0xD28CFF), Color(hex: 0xE6A8FF)], phase: 2.5, baseFraction: 0.30, amplitude: 0.060, tilt: 0.11, thickness: 0.30),
                AuthWaveLayerSpec(colors: [Color(hex: 0x4C8CFF), Color(hex: 0x5FA8FF)], phase: 3.6, baseFraction: 0.43, amplitude: 0.055, tilt: 0.12, thickness: 0.25),
                AuthWaveLayerSpec(colors: [Color(hex: 0x36C6FF), Color(hex: 0x5AD9FF)], phase: 4.7, baseFraction: 0.56, amplitude: 0.045, tilt: 0.10, thickness: 0.16)
            ]
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack(alignment: .topLeading) {
                ForEach(Array(specs.enumerated()), id: \.offset) { _, spec in
                    AuthWaveRibbonShape(
                        phase: spec.phase,
                        baseFraction: spec.baseFraction,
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
                    .frame(width: w * 1.16, height: h)
                    .offset(x: -w * 0.08)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Deep royal-blue backdrop plus two whole wave sheets. `revealed` raises the
/// password sheet from behind the top boundary as one block; `usesCode` raises
/// the second sheet over it the same way. Switching back to password lowers
/// the second sheet and reveals the first again.
struct AuthWaveStage: View {
    let revealed: Bool
    let usesCode: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let h = proxy.size.height
            let sheetHeight = h * 0.40

            ZStack(alignment: .top) {
                LinearGradient(
                    colors: [
                        Color(hex: 0x2033C8),
                        Color(hex: 0x16227F),
                        Color(hex: 0x070B24)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                RadialGradient(
                    colors: [
                        Color(hex: 0x4A7BFF).opacity(usesCode ? 0.22 : 0.32),
                        Color(hex: 0x9A6CFF).opacity(usesCode ? 0.18 : 0.10),
                        .clear
                    ],
                    center: UnitPoint(x: 0.5, y: 0.24),
                    startRadius: 0,
                    endRadius: 420
                )
                .blendMode(.plusLighter)

                ZStack(alignment: .top) {
                    sheet(.password)
                        .frame(height: sheetHeight)
                        .clipped()
                        .offset(y: revealed ? 0 : sheetHeight)
                        .animation(reduceMotion ? nil : .smooth(duration: 0.85), value: revealed)

                    sheet(.code)
                        .frame(height: sheetHeight)
                        .clipped()
                        .offset(y: (revealed && usesCode) ? 0 : sheetHeight)
                        .animation(reduceMotion ? nil : .smooth(duration: 0.85), value: usesCode)
                        .animation(reduceMotion ? nil : .smooth(duration: 0.85), value: revealed)

                    // Bottom fade melts the sheet into the base blue instead of
                    // ending on a hard clipped edge.
                    LinearGradient(
                        colors: [
                            Color.clear,
                            Color(hex: 0x111B63).opacity(0.55),
                            Color(hex: 0x101956)
                        ],
                        startPoint: UnitPoint(x: 0.5, y: 0.60),
                        endPoint: UnitPoint(x: 0.5, y: 1.0)
                    )
                    .frame(height: sheetHeight)
                    .allowsHitTesting(false)
                }
                .frame(height: sheetHeight, alignment: .top)
                .clipped()

                // Lower half darkens so form text and fields stay legible.
                LinearGradient(
                    colors: [
                        Color.clear,
                        Color(hex: 0x060A18).opacity(0.45),
                        Color(hex: 0x04060E).opacity(0.92)
                    ],
                    startPoint: UnitPoint(x: 0.5, y: 0.36),
                    endPoint: .bottom
                )
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func sheet(_ variant: AuthWaveVariant) -> some View {
        AuthWaveSheet(variant: variant)
    }
}
