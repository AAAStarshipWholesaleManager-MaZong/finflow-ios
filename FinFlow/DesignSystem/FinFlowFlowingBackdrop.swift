import SwiftUI

/// Colour set for the flowing-line backdrops used by login, lock, and Profile.
/// Every palette keeps the app's cold blue/violet language; no green.
struct FinFlowFlowPalette: Equatable {
    let baseColors: [UInt32]
    let lineColors: [UInt32]
    let glowColors: [UInt32]
    let glowCenter: UnitPoint
    let lineOpacity: Double
    let lineWidth: CGFloat
    let lineCount: Int
    let amplitude: CGFloat
    let speed: Double
    let darkOverlay: Double

    static let authPassword = FinFlowFlowPalette(
        baseColors: [0x0C1A2E, 0x07111F, 0x04070D],
        lineColors: [0x7CC4FF, 0x4C8CFF, 0x36C6FF],
        glowColors: [0x3B7DFF, 0x2FA8FF],
        glowCenter: UnitPoint(x: 0.5, y: 0.30),
        lineOpacity: 0.34,
        lineWidth: 1.1,
        lineCount: 11,
        amplitude: 0.075,
        speed: 0.34,
        darkOverlay: 0.30
    )

    static let authCode = FinFlowFlowPalette(
        baseColors: [0x150F2B, 0x0A0A1D, 0x05050D],
        lineColors: [0xB79BFF, 0x7C6CFF, 0x6FA8FF],
        glowColors: [0x6A4DFF, 0x3B7DFF],
        glowCenter: UnitPoint(x: 0.52, y: 0.30),
        lineOpacity: 0.34,
        lineWidth: 1.1,
        lineCount: 11,
        amplitude: 0.075,
        speed: 0.34,
        darkOverlay: 0.30
    )

    static let lock = FinFlowFlowPalette(
        baseColors: [0x0C1624, 0x05080E, 0x030409],
        lineColors: [0x6FAEFF, 0x3F8CFF, 0x6FE3FF],
        glowColors: [0x3B7DFF, 0x2FA8FF],
        glowCenter: UnitPoint(x: 0.5, y: 0.32),
        lineOpacity: 0.24,
        lineWidth: 0.9,
        lineCount: 9,
        amplitude: 0.065,
        speed: 0.26,
        darkOverlay: 0.34
    )

    static let profileLight = FinFlowFlowPalette(
        baseColors: [0xEDF3FC, 0xF7F9FD, 0xE8EFF9],
        lineColors: [0x6FA8FF, 0x4C8CFF, 0xA08CFF],
        glowColors: [0x9CC4FF, 0x8FD8FF],
        glowCenter: UnitPoint(x: 0.72, y: 0.18),
        lineOpacity: 0.34,
        lineWidth: 1.3,
        lineCount: 12,
        amplitude: 0.085,
        speed: 0.28,
        darkOverlay: 0.0
    )

    static let profileDark = FinFlowFlowPalette(
        baseColors: [0x070B14, 0x0B1220, 0x05070C],
        lineColors: [0x4C8CFF, 0x36C6FF, 0x7C6CFF],
        glowColors: [0x3B7DFF, 0x2A5BD7],
        glowCenter: UnitPoint(x: 0.74, y: 0.18),
        lineOpacity: 0.36,
        lineWidth: 1.1,
        lineCount: 12,
        amplitude: 0.085,
        speed: 0.28,
        darkOverlay: 0.25
    )
}

/// Flowing line backdrop: soft light pools behind a family of slowly drifting
/// ribbons, drawn with Canvas. The ribbons keep the same geometry across
/// palettes, so switching between auth password / code login cross-fades the
/// colour while the motion continues uninterrupted. Reduce Motion renders one
/// still frame.
struct FinFlowFlowingLinesBackground: View {
    let palette: FinFlowFlowPalette

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                draw(&context, size: size, time: time)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let w = max(size.width, 1)
        let h = max(size.height, 1)
        let rect = CGRect(origin: .zero, size: size)

        // Base wash.
        context.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(colors: palette.baseColors.map { Color(hex: $0) }),
                startPoint: .zero,
                endPoint: CGPoint(x: w * 0.25, y: h)
            )
        )

        // Light pools. Two slow blooms keep the centre alive behind the mark.
        let glowPoint = palette.glowCenter
        let gx = w * glowPoint.x + w * 0.035 * CGFloat(sin(time * 0.22))
        let gy = h * glowPoint.y + h * 0.03 * CGFloat(cos(time * 0.19))
        let glowRadius = max(w, h) * 0.62
        drawGlow(
            &context,
            center: CGPoint(x: gx, y: gy),
            radius: glowRadius,
            colors: palette.glowColors,
            opacity: palette.darkOverlay > 0 ? 0.48 : 0.42
        )
        let gx2 = w * (1 - glowPoint.x) + w * 0.03 * CGFloat(cos(time * 0.17))
        let gy2 = h * 0.92 + h * 0.02 * CGFloat(sin(time * 0.21))
        drawGlow(
            &context,
            center: CGPoint(x: gx2, y: gy2),
            radius: glowRadius * 0.82,
            colors: [palette.glowColors.last ?? palette.glowColors[0]],
            opacity: palette.darkOverlay > 0 ? 0.26 : 0.28
        )

        // Flowing ribbons.
        let count = max(2, palette.lineCount)
        let phase = time * palette.speed
        for index in 0..<count {
            let fraction = Double(index) / Double(max(count - 1, 1))
            let baseY = h * (0.04 + CGFloat(fraction) * 0.92)
            let amplitude = h * palette.amplitude * (0.55 + 0.55 * CGFloat(sin(Double(index) * 1.7 + 0.6)))
            let frequency = 1.15 + Double(index % 4) * 0.23
            let drift = phase * (0.55 + Double(index % 3) * 0.16) + Double(index) * 0.62
            var path = Path()
            let step: CGFloat = 10
            var x: CGFloat = -20
            var started = false
            while x <= w + 20 {
                let t = Double(x / w)
                let y = baseY
                    + amplitude * CGFloat(sin(t * 2 * Double.pi * frequency + drift))
                    + amplitude * 0.42 * CGFloat(sin(t * 2 * Double.pi * (frequency * 1.9) - drift * 0.7 + Double(index)))
                let point = CGPoint(x: x, y: y)
                if started {
                    path.addLine(to: point)
                } else {
                    path.move(to: point)
                    started = true
                }
                x += step
            }

            let colorIndex = index % palette.lineColors.count
            let color = Color(hex: palette.lineColors[colorIndex])
            let fade = (0.35 + 0.65 * abs(sin(Double(index) * 2.1 + phase * 0.6)))
            let opacity = palette.lineOpacity * (0.55 + 0.45 * fade)
            let gradient = Gradient(stops: [
                .init(color: color.opacity(0.0), location: 0),
                .init(color: color.opacity(opacity), location: 0.28),
                .init(color: color.opacity(opacity * 0.9), location: 0.68),
                .init(color: color.opacity(0.0), location: 1)
            ])
            context.stroke(
                path,
                with: .linearGradient(
                    gradient,
                    startPoint: CGPoint(x: 0, y: baseY),
                    endPoint: CGPoint(x: w, y: baseY)
                ),
                style: StrokeStyle(
                    lineWidth: palette.lineWidth * (index % 5 == 0 ? 1.7 : 1.0),
                    lineCap: .round,
                    lineJoin: .round
                )
            )
        }

        // Bottom vignette for depth and text legibility.
        if palette.darkOverlay > 0 {
            context.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: [
                        Color.clear,
                        Color.black.opacity(palette.darkOverlay)
                    ]),
                    startPoint: CGPoint(x: w * 0.5, y: h * 0.35),
                    endPoint: CGPoint(x: w * 0.5, y: h)
                )
            )
        }
    }

    private func drawGlow(
        _ context: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        colors: [UInt32],
        opacity: Double
    ) {
        let oval = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        let gradientColors = colors.enumerated().map { index, hex in
            Color(hex: hex).opacity(opacity * (index == 0 ? 1.0 : 0.35) * (1.0 - Double(index) * 0.18))
        } + [Color.clear]
        context.blendMode = .plusLighter
        context.fill(
            Path(ellipseIn: oval),
            with: .radialGradient(
                Gradient(colors: gradientColors),
                center: center,
                startRadius: 0,
                endRadius: radius
            )
        )
        context.blendMode = .normal
    }
}

// MARK: - Breathing lights (no line art)

/// Plain dark wash with slow breathing light pools. Used by login and lock after
/// removing the line background. The two pools breathe out of phase; moving
/// their centres (login method switch) is animated by the caller.
struct FinFlowBreathingLightsBackdrop: View {
    var baseColors: [UInt32]
    var primaryCenter: UnitPoint
    var secondaryCenter: UnitPoint
    var primaryColor: UInt32
    var secondaryColor: UInt32

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                LinearGradient(
                    colors: baseColors.map { Color(hex: $0) },
                    startPoint: .top,
                    endPoint: .bottom
                )

                breathingPool(
                    color: primaryColor,
                    center: primaryCenter,
                    radius: max(size.width, size.height) * 0.68,
                    peak: 0.46,
                    period: 2.6,
                    scaleRange: 0.88...1.10
                )

                breathingPool(
                    color: secondaryColor,
                    center: secondaryCenter,
                    radius: max(size.width, size.height) * 0.50,
                    peak: 0.30,
                    period: 3.1,
                    scaleRange: 0.90...1.08
                )
            }
            .frame(width: size.width, height: size.height)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func breathingPool(
        color: UInt32,
        center: UnitPoint,
        radius: CGFloat,
        peak: Double,
        period: Double,
        scaleRange: ClosedRange<CGFloat>
    ) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let breath = 0.5 - 0.5 * cos(time * 2 * Double.pi / period)
            let scale = scaleRange.lowerBound + (scaleRange.upperBound - scaleRange.lowerBound) * CGFloat(breath)
            GeometryReader { proxy in
                let size = proxy.size
                let point = CGPoint(x: size.width * center.x, y: size.height * center.y)
                RadialGradient(
                    colors: [
                        Color(hex: color).opacity(peak * (0.55 + 0.45 * breath)),
                        Color(hex: color).opacity(peak * 0.34 * (0.55 + 0.45 * breath)),
                        Color(hex: color).opacity(0.05 * breath),
                        .clear
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: radius
                )
                .frame(width: radius * 2 * scale, height: radius * 2 * scale)
                .position(x: point.x, y: point.y)
                .blendMode(.plusLighter)
            }
        }
        .allowsHitTesting(false)
    }
}
