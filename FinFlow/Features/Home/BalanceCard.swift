import SwiftUI

// MARK: - Fluid metallic card backdrop

/// Black-lacquer card art with gold guilloché engraving, a ghosted serif
/// monogram and slowly drifting champagne-gold foil threads. Animation is a
/// low-frequency 7 s loop built on TimelineView + Canvas, pauses when the app is
/// inactive and is replaced by a static frame when Reduce Motion is on.
struct HomeAssetCardBackdrop: View {
    /// Normalised finger offset (-0.5...0.5). Drives subtle parallax of the
    /// reflections and the position of the refraction highlight.
    var tilt: CGSize = .zero

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var paused: Bool {
        reduceMotion || scenePhase != .active
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused)) { timeline in
            Canvas { context, size in
                draw(&context, size: size, date: timeline.date, tilt: tilt)
            }
        }
        .accessibilityHidden(true)
    }

    private func draw(
        _ context: inout GraphicsContext,
        size: CGSize,
        date: Date,
        tilt: CGSize
    ) {
        let w = max(size.width, 1)
        let h = max(size.height, 1)
        let phase = motionPhase(for: date)

        drawBase(&context, width: w, height: h)
        drawEngraving(&context, width: w, height: h, phase: phase, tilt: tilt)
        drawGlows(&context, width: w, height: h, phase: phase, tilt: tilt)
        drawSheen(&context, width: w, height: h, phase: phase, tilt: tilt)
        drawRibbons(&context, size: size, phase: phase, tilt: tilt)
        drawTouchHighlight(&context, width: w, height: h, tilt: tilt, phase: phase)
        drawBottomShade(&context, width: w, height: h)
    }

    /// Fine gold guilloché arcs, engraved rays and a ghosted serif "F" seal.
    /// The whole engraving drifts a few points with tilt to give the lacquer
    /// depth without moving any financial text.
    private func drawEngraving(
        _ context: inout GraphicsContext,
        width: CGFloat,
        height: CGFloat,
        phase: Double,
        tilt: CGSize
    ) {
        let dx = CGFloat(tilt.width) * width * 0.025
        let dy = CGFloat(tilt.height) * height * 0.025
        let center = CGPoint(x: width * 0.86 + dx, y: height * 0.50 + dy)
        let baseRadius = min(width, height) * 0.30

        for index in 0..<9 {
            let radius = baseRadius + CGFloat(index) * min(width, height) * 0.085
            let rect = CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(FinFlowColor.heroCardAccent.opacity(0.05)),
                lineWidth: 0.7
            )
        }

        var rays = Path()
        let rayOrigin = CGPoint(x: width * 0.96 + dx, y: height * 0.05 + dy)
        for index in 0..<15 {
            let angle = Double(index) * (Double.pi / 14) - 0.18 + phase * 0.012
            let length = width * (0.52 + CGFloat(index % 3) * 0.045)
            rays.move(to: rayOrigin)
            rays.addLine(
                to: CGPoint(
                    x: rayOrigin.x - CGFloat(cos(angle)) * length,
                    y: rayOrigin.y + CGFloat(sin(angle)) * length
                )
            )
        }
        context.stroke(
            rays,
            with: .color(FinFlowColor.heroCardGoldBright.opacity(0.035)),
            lineWidth: 0.5
        )

        // A private-bank style serif monogram, ghosted into the black lacquer.
        let monogram = Text("F")
            .font(.system(size: height * 0.62, weight: .bold, design: .serif))
            .foregroundColor(FinFlowColor.heroCardAccent.opacity(0.05))
        context.draw(
            monogram,
            at: CGPoint(x: width * 0.82 + dx, y: height * 0.50 + dy),
            anchor: .center
        )
    }

    /// Refraction bloom that tracks the finger / light position.
    private func drawTouchHighlight(
        _ context: inout GraphicsContext,
        width: CGFloat,
        height: CGFloat,
        tilt: CGSize,
        phase: Double
    ) {
        let idleX = width * (0.78 + CGFloat(sin(phase)) * 0.03)
        let idleY = height * 0.24
        let lightX = idleX + CGFloat(tilt.width) * width * 0.45
        let lightY = idleY + CGFloat(tilt.height) * height * 0.45
        let radius = width * 0.52
        let rect = CGRect(x: lightX - radius, y: lightY - radius, width: radius * 2, height: radius * 2)
        let gradient = Gradient(colors: [
            FinFlowColor.heroCardGoldPale.opacity(0.10),
            FinFlowColor.heroCardAccent.opacity(0.06),
            FinFlowColor.heroCardGoldDeep.opacity(0.03),
            .clear
        ])
        context.fill(
            Path(ellipseIn: rect),
            with: .radialGradient(
                gradient,
                center: CGPoint(x: lightX, y: lightY),
                startRadius: 0,
                endRadius: radius
            )
        )
    }

    private func drawBase(_ context: inout GraphicsContext, width: CGFloat, height: CGFloat) {
        let frame = CGRect(x: 0, y: 0, width: width, height: height)
        let path = Path { path in
            path.addRect(frame)
        }
        let gradient = Gradient(colors: [FinFlowColor.heroCardTop, FinFlowColor.heroCardBottom])
        context.fill(
            path,
            with: .linearGradient(
                gradient,
                startPoint: .zero,
                endPoint: CGPoint(x: width, y: height)
            )
        )
    }

    private func drawGlows(
        _ context: inout GraphicsContext,
        width: CGFloat,
        height: CGFloat,
        phase: Double,
        tilt: CGSize
    ) {
        // Champagne-gold bloom drifting around the top-right corner.
        let topX = width * 0.84 + CGFloat(sin(phase)) * width * 0.03 + CGFloat(tilt.width) * width * 0.08
        let topY = height * 0.18 + CGFloat(cos(phase)) * height * 0.04 + CGFloat(tilt.height) * height * 0.08
        let topCenter = CGPoint(x: topX, y: topY)
        let topRadius = width * 0.46
        let topRect = CGRect(
            x: topX - topRadius,
            y: topY - topRadius,
            width: topRadius * 2,
            height: topRadius * 2
        )
        let topGradient = Gradient(colors: [
            FinFlowColor.heroCardAccent.opacity(0.10),
            FinFlowColor.heroCardGoldBright.opacity(0.03),
            .clear
        ])
        context.fill(
            Path(ellipseIn: topRect),
            with: .radialGradient(
                topGradient,
                center: topCenter,
                startRadius: 0,
                endRadius: topRadius
            )
        )

        // Deep amber-gold glow drifting around the bottom-left corner.
        let bottomX = width * 0.10 + CGFloat(cos(phase + 1.1)) * width * 0.03 + CGFloat(tilt.width) * width * 0.06
        let bottomY = height * 0.88 + CGFloat(sin(phase + 1.1)) * height * 0.03 + CGFloat(tilt.height) * height * 0.06
        let bottomCenter = CGPoint(x: bottomX, y: bottomY)
        let bottomRadius = width * 0.38
        let bottomRect = CGRect(
            x: bottomX - bottomRadius,
            y: bottomY - bottomRadius,
            width: bottomRadius * 2,
            height: bottomRadius * 2
        )
        let bottomGradient = Gradient(colors: [
            FinFlowColor.heroCardGoldDeep.opacity(0.14),
            .clear
        ])
        context.fill(
            Path(ellipseIn: bottomRect),
            with: .radialGradient(
                bottomGradient,
                center: bottomCenter,
                startRadius: 0,
                endRadius: bottomRadius
            )
        )
    }

    private func drawSheen(
        _ context: inout GraphicsContext,
        width: CGFloat,
        height: CGFloat,
        phase: Double,
        tilt: CGSize
    ) {
        let normalized = phase / (2 * Double.pi)
        let sweepX = width * (CGFloat(normalized) * 1.55 - 0.35) + CGFloat(tilt.width) * width * 0.12
        let sweepRect = CGRect(
            x: sweepX,
            y: -height * 0.25,
            width: width * 0.26,
            height: height * 1.5
        )
        let sweepPath = Path { path in
            path.addRect(sweepRect)
        }
        let gradient = Gradient(colors: [
            FinFlowColor.heroCardGoldPale.opacity(0.0),
            FinFlowColor.heroCardGoldPale.opacity(0.05),
            FinFlowColor.heroCardGoldPale.opacity(0.0)
        ])
        context.fill(
            sweepPath,
            with: .linearGradient(
                gradient,
                startPoint: CGPoint(x: sweepX, y: 0),
                endPoint: CGPoint(x: sweepX + width * 0.26, y: 0)
            )
        )
    }

    private func drawRibbons(
        _ context: inout GraphicsContext,
        size: CGSize,
        phase: Double,
        tilt: CGSize
    ) {
        let width = max(size.width, 1)
        let ribbonColors: [Color] = [
            FinFlowColor.heroCardGoldBright,
            FinFlowColor.heroCardAccent,
            FinFlowColor.heroCardGoldDeep
        ]

        for index in ribbonColors.indices {
            let color = ribbonColors[index]
            let path = ribbonPath(size: size, index: index, phase: phase, tilt: tilt)

            var glow = context
            let blurRadius: CGFloat = 10 + CGFloat(index) * 3
            glow.addFilter(.blur(radius: blurRadius))
            glow.opacity = 0.22 - Double(index) * 0.04
            let glowGradient = Gradient(colors: [
                color.opacity(0.0),
                color.opacity(0.30),
                FinFlowColor.heroCardAccent.opacity(0.14),
                color.opacity(0.0)
            ])
            let glowStyle = StrokeStyle(lineWidth: 14, lineCap: .round, lineJoin: .round)
            glow.stroke(
                path,
                with: .linearGradient(
                    glowGradient,
                    startPoint: .zero,
                    endPoint: CGPoint(x: width, y: 0)
                ),
                style: glowStyle
            )

            var thread = context
            thread.opacity = 0.36
            let threadGradient = Gradient(colors: [
                FinFlowColor.heroCardGoldPale.opacity(0.0),
                FinFlowColor.heroCardGoldPale.opacity(0.36),
                color.opacity(0.30),
                FinFlowColor.heroCardGoldPale.opacity(0.0)
            ])
            let threadStyle = StrokeStyle(lineWidth: 0.9, lineCap: .round, lineJoin: .round)
            thread.stroke(
                path,
                with: .linearGradient(
                    threadGradient,
                    startPoint: .zero,
                    endPoint: CGPoint(x: width, y: 0)
                ),
                style: threadStyle
            )
        }
    }

    private func drawBottomShade(
        _ context: inout GraphicsContext,
        width: CGFloat,
        height: CGFloat
    ) {
        let frame = CGRect(x: 0, y: 0, width: width, height: height)
        let path = Path { path in
            path.addRect(frame)
        }
        let gradient = Gradient(colors: [
            Color.black.opacity(0.0),
            Color.black.opacity(0.0),
            Color.black.opacity(0.32)
        ])
        context.fill(
            path,
            with: .linearGradient(
                gradient,
                startPoint: .zero,
                endPoint: CGPoint(x: 0, y: height)
            )
        )
    }

    private func motionPhase(for date: Date) -> Double {
        guard !reduceMotion else { return 0 }
        let period = 7.0
        let seconds = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period)
        let normalized = (seconds < 0 ? seconds + period : seconds) / period
        return normalized * 2 * Double.pi
    }

    private func ribbonPath(size: CGSize, index: Int, phase: Double, tilt: CGSize) -> Path {
        let w = max(size.width, 1)
        let h = max(size.height, 1)
        let indexValue = Double(index)
        let baseY = h * (0.78 + CGFloat(index) * 0.075) + CGFloat(tilt.height) * h * 0.06
        let amplitude = h * (0.055 + CGFloat(index) * 0.015)
        let shift = CGFloat(sin(phase + indexValue * 1.4)) * amplitude + CGFloat(tilt.width) * w * 0.04
        let shift2 = CGFloat(cos(phase + indexValue * 1.1)) * amplitude

        var path = Path()
        path.move(to: CGPoint(x: -w * 0.15, y: baseY + shift))
        path.addCurve(
            to: CGPoint(x: w * 1.15, y: baseY - shift2),
            control1: CGPoint(x: w * 0.30, y: baseY - h * 0.16 - shift2),
            control2: CGPoint(x: w * 0.66, y: baseY + h * 0.14 + shift)
        )
        return path
    }
}

// MARK: - Personal assets card face

/// Shared refraction band. It follows the finger instead of moving the
/// financial text, and is used by both the personal-assets and spending cards.
private struct HomeCardRefractionSheen: View {
    let tilt: CGSize

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0.00),
                .init(color: FinFlowColor.heroCardGoldBright.opacity(0.06), location: 0.28),
                .init(color: FinFlowColor.heroCardGoldPale.opacity(0.12), location: 0.50),
                .init(color: FinFlowColor.heroCardGoldDeep.opacity(0.05), location: 0.70),
                .init(color: .clear, location: 1.00)
            ],
            startPoint: UnitPoint(x: 0.05 + tilt.width * 1.05, y: -0.25 + tilt.height * 0.70),
            endPoint: UnitPoint(x: 0.95 + tilt.width * 1.05, y: 1.25 + tilt.height * 0.70)
        )
        .blendMode(.screen)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct HomeCardTiltModifier: ViewModifier {
    let tilt: CGSize

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(
                .degrees(Double(tilt.height) * 5.0),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.65
            )
            .rotation3DEffect(
                .degrees(Double(-tilt.width) * 6.2),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.65
            )
            .offset(x: tilt.width * 9, y: tilt.height * 7)
            .scaleEffect(1 + min(abs(tilt.width) + abs(tilt.height), 1.4) * 0.012)
            .shadow(
                color: Color.black.opacity(0.18 + Double(min(abs(tilt.width) + abs(tilt.height), 1.4)) * 0.12),
                radius: 18 + min(abs(tilt.width) + abs(tilt.height), 1.4) * 10,
                x: -tilt.width * 14,
                y: 10 + tilt.height * 8
            )
    }
}

private extension View {
    func homeCardTilt(_ tilt: CGSize) -> some View {
        modifier(HomeCardTiltModifier(tilt: tilt))
    }
}

/// Fixed 1.585:1 obsidian asset card. Keeps every financial value from the
/// previous dashboard (total, account count, month delta, income, expense, net,
/// savings rate and progress bar) and never stretches vertically when expanded.
struct HomeAssetCardFace: View {
    let snapshot: HomeSnapshot
    let isExpanded: Bool
    var tilt: CGSize = .zero

    @Environment(\.finFlowHideAmounts) private var hideAmounts
    @ScaledMetric(relativeTo: .largeTitle) private var amountSize: CGFloat = 30

    var body: some View {
        Color.clear
            .aspectRatio(1.585, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay {
                ZStack {
                    HomeAssetCardBackdrop(tilt: CGSize(width: tilt.width * 1.5, height: tilt.height * 1.5))
                    HomeCardRefractionSheen(tilt: tilt)
                    cardContent
                        .dynamicTypeSize(.medium ... .xLarge)
                }
                .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    FinFlowColor.heroCardGoldBright.opacity(0.82),
                                    FinFlowColor.heroCardAccent.opacity(0.30),
                                    FinFlowColor.heroCardGoldDeep.opacity(0.78)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                        .allowsHitTesting(false)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: FinFlowRadius.card - 6, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    FinFlowColor.heroCardGoldPale.opacity(0.18),
                                    FinFlowColor.heroCardGoldDeep.opacity(0.04)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.5
                        )
                        .padding(6)
                        .allowsHitTesting(false)
                }
                .shadow(color: Color.black.opacity(0.22), radius: 18, x: 0, y: 10)
                .homeCardTilt(tilt)
            }
            .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous))
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerRow
                .padding(.top, 2)

            MoneyText(
                amount: snapshot.totalBalance,
                sign: .none,
                font: .system(size: amountSize, weight: .semibold),
                color: FinFlowColor.heroCardInk
            )
            .lineLimit(1)
            .minimumScaleFactor(0.50)
            .padding(.top, 4)

            deltaLine
                .padding(.top, 3)

            Spacer(minLength: 6)

            metricsRow

            Spacer(minLength: 6)

            savingsBlock
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
    }

    private var headerRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("总资产")
                .font(FinFlowFont.caption.weight(.medium))
                .foregroundStyle(FinFlowColor.heroCardSecondary)

            Spacer(minLength: 8)

            HStack(spacing: 4) {
                Text(L10n.format("%lld 个账户", snapshot.accountCount))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
            }
            .font(FinFlowFont.caption)
            .foregroundStyle(FinFlowColor.heroCardSecondary)
        }
        .accessibilityHidden(true)
    }

    private var deltaLine: some View {
        HStack(spacing: 4) {
            Image(systemName: snapshot.assetChange > 0
                  ? "arrow.up.right"
                  : (snapshot.assetChange < 0 ? "arrow.down.right" : "minus"))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(deltaTint)
            Text("较上月")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.heroCardSecondary)
            MoneyText(
                amount: snapshot.assetChange,
                sign: .automatic,
                font: FinFlowFont.caption.weight(.semibold),
                color: deltaTint
            )
            .lineLimit(1)
            .minimumScaleFactor(0.72)
        }
    }

    private var deltaTint: Color {
        if snapshot.assetChange > 0 { return FinFlowColor.heroCardIncome }
        if snapshot.assetChange < 0 { return FinFlowColor.heroCardExpense }
        return FinFlowColor.heroCardSecondary
    }

    private var metricsRow: some View {
        HStack(alignment: .top, spacing: 0) {
            metric(
                title: "收入",
                amount: snapshot.monthIncome,
                tint: FinFlowColor.heroCardIncome
            )
            metricDivider
            metric(
                title: "支出",
                amount: snapshot.monthExpense,
                tint: FinFlowColor.heroCardExpense
            )
            metricDivider
            metric(
                title: "净结余",
                amount: snapshot.monthNet,
                tint: snapshot.monthNet >= 0 ? FinFlowColor.heroCardInk : FinFlowColor.heroCardExpense
            )
        }
    }

    private func metric(title: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(LocalizedStringKey(title))
                .font(.system(.caption2, design: .default, weight: .medium))
                .foregroundStyle(FinFlowColor.heroCardSecondary)
            MoneyText(
                amount: amount,
                sign: .none,
                font: .system(.subheadline, design: .default, weight: .semibold),
                color: tint
            )
            .lineLimit(1)
            .minimumScaleFactor(0.50)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(FinFlowColor.heroCardInk.opacity(0.14))
            .frame(width: 0.5, height: 30)
            .padding(.horizontal, 10)
    }

    private var savingsBlock: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text("本月储蓄率")
                    .font(.system(.caption2, design: .default, weight: .medium))
                    .foregroundStyle(FinFlowColor.heroCardSecondary)
                Spacer(minLength: 8)
                Text(savingsRateLabel)
                    .font(FinFlowFont.label.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(FinFlowColor.heroCardInk)
            }

            GeometryReader { proxy in
                let width = max(proxy.size.width, 1)
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(FinFlowColor.heroCardInk.opacity(0.14))
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [FinFlowColor.heroCardGoldDeep, FinFlowColor.heroCardGoldBright],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(5, width * savingsProgress))
                }
            }
            .frame(height: 5)
            .opacity(hideAmounts ? 0.4 : 1)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private var savingsRateLabel: String {
        guard !hideAmounts else { return "••••" }
        guard snapshot.monthIncome > 0 else { return "—" }
        return FinFlowFormat.percent(snapshot.savingsRate)
    }

    private var savingsProgress: Double {
        guard !hideAmounts, snapshot.monthIncome > 0 else { return 0 }
        return min(max(snapshot.savingsRate, 0), 1)
    }
}

// MARK: - Degraded everyday-spending card face

/// Degraded (no-account) mode stays on the same 1.585:1 obsidian card and keeps
/// all existing labels from the previous monthly overview.
struct HomeSpendingCardFace: View {
    let snapshot: HomeSnapshot
    let isExpanded: Bool
    var tilt: CGSize = .zero

    @Environment(\.finFlowHideAmounts) private var hideAmounts
    @ScaledMetric(relativeTo: .largeTitle) private var amountSize: CGFloat = 30

    private var expenseDelta: Decimal {
        snapshot.monthExpense - snapshot.previousMonthExpense
    }

    var body: some View {
        Color.clear
            .aspectRatio(1.585, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay {
                ZStack {
                    HomeAssetCardBackdrop(tilt: CGSize(width: tilt.width * 1.5, height: tilt.height * 1.5))
                    HomeCardRefractionSheen(tilt: tilt)
                    cardContent
                        .dynamicTypeSize(.medium ... .xLarge)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                FinFlowColor.heroCardGoldBright.opacity(0.82),
                                FinFlowColor.heroCardAccent.opacity(0.30),
                                FinFlowColor.heroCardGoldDeep.opacity(0.78)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: FinFlowRadius.card - 6, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                FinFlowColor.heroCardGoldPale.opacity(0.18),
                                FinFlowColor.heroCardGoldDeep.opacity(0.04)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.5
                    )
                    .padding(6)
            }
            .shadow(color: Color.black.opacity(0.22), radius: 18, x: 0, y: 10)
            .homeCardTilt(tilt)
            .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous))
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerRow

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("本月花销")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.heroCardInk)
                Spacer(minLength: 8)
                Text("支出")
                    .font(.system(.caption2, design: .default, weight: .medium))
                    .foregroundStyle(FinFlowColor.heroCardSecondary)
            }
            .padding(.top, 6)

            MoneyText(
                amount: snapshot.monthExpense,
                sign: .none,
                font: .system(size: amountSize, weight: .semibold),
                color: FinFlowColor.heroCardInk
            )
            .lineLimit(1)
            .minimumScaleFactor(0.50)
            .padding(.top, 2)

            deltaLine
                .padding(.top, 2)

            Spacer(minLength: 6)

            metricsRow
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
    }

    private var headerRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("本月日常花销概览")
                .font(FinFlowFont.caption.weight(.medium))
                .foregroundStyle(FinFlowColor.heroCardSecondary)
            Spacer(minLength: 8)
            Text(snapshot.monthTitle)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.heroCardSecondary)
                .lineLimit(1)
        }
    }

    private var deltaLine: some View {
        HStack(spacing: 4) {
            Image(systemName: expenseDelta > 0
                  ? "arrow.up.right"
                  : (expenseDelta < 0 ? "arrow.down.right" : "minus"))
                .font(.system(size: 10, weight: .semibold))
            Text(deltaLabel)
                .font(FinFlowFont.caption)
            MoneyText(
                amount: abs(expenseDelta),
                sign: .none,
                font: FinFlowFont.caption.weight(.semibold),
                color: expenseDelta > 0 ? FinFlowColor.heroCardExpense : FinFlowColor.heroCardIncome
            )
            .lineLimit(1)
            .minimumScaleFactor(0.72)
        }
        .foregroundStyle(FinFlowColor.heroCardSecondary)
    }

    private var deltaLabel: String {
        if expenseDelta > 0 { return L10n.string("比上月多") }
        if expenseDelta < 0 { return L10n.string("比上月少") }
        return L10n.string("与上月持平")
    }

    private var metricsRow: some View {
        HStack(alignment: .top, spacing: 0) {
            metric(
                title: "收入",
                amount: snapshot.monthIncome,
                tint: FinFlowColor.heroCardIncome
            )
            metricDivider
            metric(
                title: "净结余",
                amount: snapshot.monthNet,
                tint: snapshot.monthNet >= 0 ? FinFlowColor.heroCardInk : FinFlowColor.heroCardExpense
            )
            metricDivider
            VStack(alignment: .leading, spacing: 2) {
                Text("储蓄率")
                    .font(.system(.caption2, design: .default, weight: .medium))
                    .foregroundStyle(FinFlowColor.heroCardSecondary)
                Text(savingsRateLabel)
                    .font(.system(.subheadline, design: .default, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(FinFlowColor.heroCardInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, 4)
    }

    private func metric(title: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(LocalizedStringKey(title))
                .font(.system(.caption2, design: .default, weight: .medium))
                .foregroundStyle(FinFlowColor.heroCardSecondary)
            MoneyText(
                amount: amount,
                sign: .none,
                font: .system(.subheadline, design: .default, weight: .semibold),
                color: tint
            )
            .lineLimit(1)
            .minimumScaleFactor(0.50)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(FinFlowColor.heroCardInk.opacity(0.14))
            .frame(width: 0.5, height: 30)
            .padding(.horizontal, 10)
    }

    private var savingsRateLabel: String {
        guard !hideAmounts else { return "•••" }
        guard snapshot.monthIncome > 0 else { return "—" }
        return FinFlowFormat.percent(snapshot.savingsRate)
    }
}

// MARK: - Expandable section

/// Tapping the personal-assets card expands real cash-flow details and recent
/// transactions underneath while the card face keeps its 1.585:1 ratio. Tapping
/// again collapses in reverse. Degraded mode stays a static card so its labels
/// remain directly accessible.
struct HomeAssetCardSection: View {
    let snapshot: HomeSnapshot
    let now: Date
    let onOpenEntry: (LedgerEntry) -> Void
    let onShowAll: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.finFlowHideAmounts) private var hideAmounts
    @State private var isExpanded = false
    @State private var revealSummary = false
    @State private var revealEntries = false
    @State private var touchTilt = CGSize.zero

    private var hasPersonalAssets: Bool {
        snapshot.assetMode == .personalAssets
    }

    private var recentEntries: [LedgerEntry] {
        Array(snapshot.recentEntries.prefix(5))
    }

    var body: some View {
        Group {
            if hasPersonalAssets {
                personalAssetsSection
            } else {
                spendingSection
            }
        }
    }

    private var personalAssetsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HomeAssetCardFace(
                snapshot: snapshot,
                isExpanded: isExpanded,
                tilt: touchTilt
            )
            .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous))
            // Tap and swipe are deliberately separate handlers. A tap toggles
            // the detail panel; finger movement only tilts the card and never
            // toggles expansion.
            .onTapGesture {
                toggleExpansion()
            }
            .simultaneousGesture(tiltGesture)
            .animation(
                reduceMotion ? nil : .interactiveSpring(response: 0.20, dampingFraction: 0.80),
                value: touchTilt
            )
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("home.balanceCard")
            .accessibilityHint(isExpanded ? "收起本月现金流与近期交易" : "展开本月现金流与近期交易")
            .accessibilityAction {
                toggleExpansion()
            }

            if isExpanded {
                detailPanel
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .move(edge: .top)),
                        removal: .opacity
                    ))
            }
        }
    }

    private var spendingSection: some View {
        HomeSpendingCardFace(snapshot: snapshot, isExpanded: false, tilt: touchTilt)
            .simultaneousGesture(tiltGesture)
            .animation(
                reduceMotion ? nil : .interactiveSpring(response: 0.22, dampingFraction: 0.80),
                value: touchTilt
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("home.spendingOverview")
    }

    private var detailPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            summaryBlock
                .opacity(revealSummary ? 1 : 0)

            transactionsBlock
                .opacity(revealEntries ? 1 : 0)
        }
        .padding(18)
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                .strokeBorder(FinFlowColor.hairline, lineWidth: 0.7)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.assetDetail")
    }

    private var summaryBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("本月现金流")
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                Spacer(minLength: 8)
                Text(snapshot.monthTitle)
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            cashflowRow(
                title: "收入",
                amount: snapshot.monthIncome,
                tint: FinFlowColor.income
            )
            cashflowRow(
                title: "支出",
                amount: snapshot.monthExpense,
                tint: FinFlowColor.expense,
                detail: expenseChangeLabel
            )
            cashflowRow(
                title: "净结余",
                amount: snapshot.monthNet,
                tint: snapshot.monthNet >= 0 ? FinFlowColor.ink : FinFlowColor.expense,
                detail: netChangeLabel
            )
        }
    }

    private func cashflowRow(
        title: String,
        amount: Decimal,
        tint: Color,
        detail: String? = nil
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(title))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                if let detail {
                    Text(LocalizedStringKey(detail))
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
            }
            Spacer(minLength: 8)
            MoneyText(
                amount: amount,
                sign: .none,
                font: .system(.subheadline, design: .default, weight: .semibold),
                color: tint
            )
            .lineLimit(1)
            .minimumScaleFactor(0.65)
        }
        .accessibilityElement(children: .combine)
    }

    private var transactionsBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text("近期交易")
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                Spacer(minLength: 8)
                Button {
                    FinFlowHaptics.selection()
                    onShowAll()
                } label: {
                    Text("全部账单")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.brandInk)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.95))
                .accessibilityIdentifier("home.assetDetail.all")
            }

            if recentEntries.isEmpty {
                Text("还没有交易记录")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .padding(.vertical, 16)
            } else {
                ForEach(recentEntries) { entry in
                    Button {
                        FinFlowHaptics.selection()
                        onOpenEntry(entry)
                    } label: {
                        LedgerRow(entry: entry, now: now)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.995, pressedOpacity: 0.76))
                    .accessibilityHint("查看账单详情")

                    if entry.id != recentEntries.last?.id {
                        Rectangle()
                            .fill(FinFlowColor.hairline)
                            .frame(height: 0.5)
                            .padding(.leading, FinFlowLayout.rowIconSize + FinFlowLayout.groupSpacing)
                    }
                }
            }
        }
    }

    private var expenseChangeLabel: String {
        guard snapshot.previousMonthExpense > 0 else { return L10n.string("上月没有支出记录") }
        let delta = snapshot.monthExpense - snapshot.previousMonthExpense
        if delta > 0 { return L10n.format("比上月多 %@", FinFlowFormat.money(delta, masked: hideAmounts)) }
        if delta < 0 { return L10n.format("比上月少 %@", FinFlowFormat.money(-delta, masked: hideAmounts)) }
        return L10n.string("与上月持平")
    }

    private var netChangeLabel: String {
        let delta = snapshot.monthNet - snapshot.previousMonthNet
        if delta > 0 { return L10n.format("比上月增加 %@", FinFlowFormat.money(delta, masked: hideAmounts)) }
        if delta < 0 { return L10n.format("比上月减少 %@", FinFlowFormat.money(-delta, masked: hideAmounts)) }
        return L10n.string("与上月持平")
    }

    /// A short-distance drag lets the card tilt and slide its refraction with
    /// the finger. The threshold is intentionally tiny so the card responds as
    /// soon as the fingertip moves; taps still toggle expansion and vertical
    /// swipes still scroll because the gesture is simultaneous.
    private var tiltGesture: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                guard !reduceMotion else { return }
                let nx = min(max(value.translation.width / 230, -0.75), 0.75)
                let ny = min(max(value.translation.height / 150, -0.75), 0.75)
                touchTilt = CGSize(width: nx, height: ny)
            }
            .onEnded { _ in
                withAnimation(reduceMotion ? nil : FinFlowMotion.elasticSpring) {
                    touchTilt = .zero
                }
            }
    }

    private func toggleExpansion() {
        FinFlowHaptics.light()
        if isExpanded {
            revealSummary = false
            revealEntries = false
            withAnimation(reduceMotion ? nil : FinFlowMotion.cardExpandSpring) {
                isExpanded = false
            }
            return
        }

        revealSummary = false
        revealEntries = false
        withAnimation(reduceMotion ? nil : FinFlowMotion.cardExpandSpring) {
            isExpanded = true
        }

        if reduceMotion {
            revealSummary = true
            revealEntries = true
            return
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 110_000_000)
            withAnimation(.easeOut(duration: 0.2)) {
                revealSummary = true
            }
            try? await Task.sleep(nanoseconds: 90_000_000)
            withAnimation(.easeOut(duration: 0.2)) {
                revealEntries = true
            }
        }
    }
}
