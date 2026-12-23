import SwiftUI
import UIKit

// MARK: - Button styles

struct FFPressableStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.96
    var pressedOpacity: Double = 0.9

    func makeBody(configuration: Configuration) -> some View {
        FFPressableBody(
            configuration: configuration,
            pressedScale: pressedScale,
            pressedOpacity: pressedOpacity
        )
    }

    private struct FFPressableBody: View {
        let configuration: ButtonStyleConfiguration
        let pressedScale: CGFloat
        let pressedOpacity: Double

        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1)
                .opacity(configuration.isPressed ? pressedOpacity : 1)
                .animation(
                    reduceMotion ? nil : FinFlowMotion.bouncy,
                    value: configuration.isPressed
                )
                .sensoryFeedback(.impact(weight: .light, intensity: 0.55), trigger: configuration.isPressed) { _, pressed in
                    pressed && !reduceMotion
                }
        }
    }
}

extension View {
    /// Reserve clear bottom space inside a NavigationStack page so scroll content
    /// never finishes under the floating native tab bar.
    func ffBottomNavigationClearance() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: FinFlowLayout.contentBottomInset)
                .accessibilityHidden(true)
        }
    }
}

struct FFPrimaryButtonStyle: ButtonStyle {
    var tint: Color = FinFlowColor.brand

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.white)
            .background(
                RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tint, tint.opacity(0.84)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

// MARK: - Native glass buttons

/// Round icon button used for sheet dismissal and other secondary actions.
/// iOS 26 renders the system glass button; older systems get the FinFlow material fallback.
struct GlassCircleIconButton: View {
    let systemName: String
    let accessibilityLabel: String
    let action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                Image(systemName: systemName)
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.regular)
            .accessibilityLabel(accessibilityLabel)
        } else {
            Button(action: action) {
                Image(systemName: systemName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 44, height: 44)
                    .ffGlass(in: Circle(), interactive: true)
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.92))
            .accessibilityLabel(accessibilityLabel)
        }
    }
}

// MARK: - Haptics

enum FinFlowHaptics {
    // These helpers are only invoked from UI callbacks on the main thread. `assumeIsolated`
    // keeps them usable from non-isolated closures such as SwiftUI button actions.
    static func selection() {
        MainActor.assumeIsolated {
            UISelectionFeedbackGenerator().selectionChanged()
        }
    }

    static func light() {
        MainActor.assumeIsolated {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    static func medium() {
        MainActor.assumeIsolated {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
    }

    static func success() {
        MainActor.assumeIsolated {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
}

// MARK: - Flow Lines brand motif

struct FlowField: View {
    var color: Color = .white
    var lineOpacity: Double = 0.08

    var body: some View {
        Canvas { context, size in
            let lineCount = 5
            for index in 0..<lineCount {
                let offset = CGFloat(index) * 24
                let baseY = size.height * 0.60 + offset - 48
                var path = Path()
                path.move(to: CGPoint(x: -30, y: baseY))
                path.addCurve(
                    to: CGPoint(x: size.width + 30, y: baseY - 54),
                    control1: CGPoint(x: size.width * 0.28, y: baseY - 50),
                    control2: CGPoint(x: size.width * 0.62, y: baseY + 26)
                )
                context.stroke(
                    path,
                    with: .color(color.opacity(lineOpacity)),
                    style: StrokeStyle(lineWidth: 1, lineCap: .round)
                )
            }

            var arc = Path()
            arc.addEllipse(in: CGRect(
                x: size.width - 132,
                y: -104,
                width: 230,
                height: 230
            ))
            context.stroke(
                arc,
                with: .color(color.opacity(lineOpacity * 0.9)),
                lineWidth: 1
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Section divider

/// One hairline used to separate borderless sections instead of wrapping each
/// section in a white card.
struct FinFlowDivider: View {
    var body: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(height: 0.8)
            .accessibilityHidden(true)
    }
}

// MARK: - Ambient background

struct FinFlowBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                FinFlowColor.background

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                FinFlowColor.brand.opacity(colorScheme == .dark ? 0.22 : 0.19),
                                FinFlowColor.brand.opacity(0.04),
                                .clear
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: 230
                        )
                    )
                    .frame(width: 520, height: 520)
                    .position(x: proxy.size.width - 16, y: -26)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(hex: 0x60A5FA).opacity(colorScheme == .dark ? 0.10 : 0.11),
                                .clear
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: 210
                        )
                    )
                    .frame(width: 460, height: 460)
                    .position(x: 6, y: proxy.size.height * 0.58)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Money text

enum MoneySign: Equatable {
    case none
    case plus
    case minus
    case automatic
}

private struct FinFlowHideAmountsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var finFlowHideAmounts: Bool {
        get { self[FinFlowHideAmountsKey.self] }
        set { self[FinFlowHideAmountsKey.self] = newValue }
    }
}

struct MoneyText: View {
    let amount: Decimal
    var sign: MoneySign = .none
    var font: Font = FinFlowFont.label
    var color: Color = FinFlowColor.ink

    @Environment(\.finFlowHideAmounts) private var hideAmounts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(displayText)
            .font(font)
            .monospacedDigit()
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : FinFlowMotion.value, value: displayText)
            .accessibilityLabel(hideAmounts ? "金额已隐藏" : displayText)
    }

    private var displayText: String {
        if hideAmounts { return "••••••" }

        let magnitude = amount < 0 ? -amount : amount
        let formatted = FinFlowFormat.money(magnitude)

        switch sign {
        case .none:
            return amount < 0 ? "−\(formatted)" : formatted
        case .plus:
            return "+\(formatted)"
        case .minus:
            return "−\(formatted)"
        case .automatic:
            if amount > 0 { return "+\(formatted)" }
            if amount < 0 { return "−\(formatted)" }
            return formatted
        }
    }
}
