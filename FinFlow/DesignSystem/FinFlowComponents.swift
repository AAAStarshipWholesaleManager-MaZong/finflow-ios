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
            .foregroundStyle(FinFlowColor.onBrand)
            .background(
                RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                    .fill(tint)
            )
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .animation(FinFlowMotion.quick, value: configuration.isPressed)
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

// MARK: - Collapsing scroll header

/// Collapses a pinned top bar once a scroll view passes `collapseAfter` points.
/// Uses the system scroll geometry (iOS 18+) with hysteresis so a bar never
/// flickers between its full and compact heights.
private struct FFCollapsingHeaderModifier: ViewModifier {
    @Binding var isCollapsed: Bool
    let collapseAfter: CGFloat
    let expandBelow: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, scrolled in
                let shouldCollapse = isCollapsed ? scrolled > expandBelow : scrolled > collapseAfter
                guard shouldCollapse != isCollapsed else { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                    isCollapsed = shouldCollapse
                }
            }
        } else {
            content
        }
    }
}

extension View {
    /// Collapses the screen header when the attached scroll view scrolls down.
    func ffCollapsingHeader(
        isCollapsed: Binding<Bool>,
        collapseAfter: CGFloat = 44,
        expandBelow: CGFloat = 18
    ) -> some View {
        modifier(
            FFCollapsingHeaderModifier(
                isCollapsed: isCollapsed,
                collapseAfter: collapseAfter,
                expandBelow: expandBelow
            )
        )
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
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }
}

// MARK: - Section heading

/// Shared section heading language: one medium-weight title, optional quiet
/// secondary caption and optional trailing action. No icons, capsules or
/// decorative eyebrow labels.
struct FFSectionHeader<Trailing: View>: View {
    let title: String
    var subtitle: String?
    let trailing: Trailing

    init(
        _ title: String,
        subtitle: String? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.groupSpacing) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
            }
            Spacer(minLength: FinFlowLayout.tightSpacing)
            trailing
        }
    }
}

extension FFSectionHeader where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

// MARK: - Slim progress bar

/// Native-feeling progress bar used for budgets and savings rate. Track uses a
/// system fill and the fill is a single flat tint rather than a gradient.
struct FFProgressBar: View {
    let progress: Double
    var tint: Color = FinFlowColor.brand
    var height: CGFloat = 5

    var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)
            let clamped = min(max(progress, 0), 1)
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(FinFlowColor.surfaceMuted)
                Capsule(style: .continuous)
                    .fill(tint)
                    .frame(width: max(height, width * clamped))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - Ambient background

/// Deliberately flat system background. The old radial colour washes were
/// removed so financial data sits on a calm canvas in both appearances.
struct FinFlowBackground: View {
    var body: some View {
        FinFlowColor.background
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
