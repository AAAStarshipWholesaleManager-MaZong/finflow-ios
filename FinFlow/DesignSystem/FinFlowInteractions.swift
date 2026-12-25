import SwiftUI
import UIKit

// MARK: - 3D tilt light panel

/// A panel that tilts toward the touch, sweeps a soft light across itself and
/// springs back to rest on release. Used on summary panels, never on scrolling
/// text surfaces that need to keep a stable hit area.
struct FFTiltPanel<Content: View>: View {
    var cornerRadius: CGFloat = FinFlowRadius.container
    var maxTilt: Double = 8
    private let content: Content

    @State private var tilt = CGSize.zero
    @State private var sheen: CGFloat = -0.7
    @State private var measuredSize = CGSize.zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        cornerRadius: CGFloat = FinFlowRadius.container,
        maxTilt: Double = 8,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.maxTilt = maxTilt
        self.content = content()
    }

    var body: some View {
        content
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: FFTiltSizeKey.self, value: proxy.size)
                }
            )
            .onPreferenceChange(FFTiltSizeKey.self) { size in
                measuredSize = size
            }
            .overlay {
                if !reduceMotion {
                    sheenLayer
                }
            }
            .rotation3DEffect(
                .degrees(Double(tilt.height) * maxTilt),
                axis: (x: 1, y: 0, z: 0),
                perspective: 0.55
            )
            .rotation3DEffect(
                .degrees(Double(tilt.width) * maxTilt),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.55
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(
                color: Color.black.opacity(tilt == .zero ? 0.09 : 0.15),
                radius: tilt == .zero ? 14 : 20,
                x: 0,
                y: tilt == .zero ? 6 : 10
            )
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .simultaneousGesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .local)
                    .onChanged { value in
                        guard !reduceMotion,
                              measuredSize.width > 0,
                              measuredSize.height > 0 else { return }
                        let nx = min(max(value.location.x / measuredSize.width, 0), 1) - 0.5
                        let ny = min(max(value.location.y / measuredSize.height, 0), 1) - 0.5
                        tilt = CGSize(width: nx, height: ny)
                        sheen = nx * 1.9
                    }
                    .onEnded { _ in
                        withAnimation(reduceMotion ? nil : FinFlowMotion.bouncy) {
                            tilt = .zero
                            sheen = -0.7
                        }
                    }
            )
            .animation(reduceMotion ? nil : FinFlowMotion.quick, value: tilt)
    }

    private var sheenLayer: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)
            let lit = tilt != .zero
            LinearGradient(
                colors: [.clear, Color.white.opacity(0.12), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(width: width * 0.56)
            .rotationEffect(.degrees(16))
            .offset(x: sheen * width, y: -proxy.size.height * 0.1)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .opacity(lit ? 1 : 0)
            .blendMode(.plusLighter)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct FFTiltSizeKey: PreferenceKey {
    static var defaultValue: CGSize { .zero }

    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next.width > 0, next.height > 0 {
            value = next
        }
    }
}

// MARK: - Fluid capsule that morphs into a panel

/// A capsule-shaped control that expands in place into a larger panel using a
/// high-damping spring. The surface is one `matchedGeometryEffect` shape, so the
/// material stretches continuously instead of cross-fading two unrelated cards.
struct FFFluidPanel<Collapsed: View, Expanded: View>: View {
    @Binding var isExpanded: Bool
    private let collapsed: Collapsed
    private let expanded: Expanded

    @Namespace private var surfaceNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        isExpanded: Binding<Bool>,
        @ViewBuilder collapsed: () -> Collapsed,
        @ViewBuilder expanded: () -> Expanded
    ) {
        _isExpanded = isExpanded
        self.collapsed = collapsed()
        self.expanded = expanded()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isExpanded {
                expanded
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            } else {
                collapsed
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            let radius = isExpanded ? FinFlowRadius.card : FinFlowRadius.compactCard + 2
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(FinFlowColor.surface)
                .matchedGeometryEffect(id: "fluid.surface", in: surfaceNamespace)
        }
        .clipShape(
            RoundedRectangle(
                cornerRadius: isExpanded ? FinFlowRadius.card : FinFlowRadius.compactCard + 2,
                style: .continuous
            )
        )
        .animation(reduceMotion ? nil : FinFlowMotion.fluid, value: isExpanded)
    }
}

// MARK: - Animated diffused glow border

/// Rotating gradient stroke with a soft halo, drawn over a panel. The base
/// material stays the panel's own glass/surface; this only adds the lit edge.
struct FFGlowBorder: View {
    var cornerRadius: CGFloat = FinFlowRadius.container
    var lineWidth: CGFloat = 1.4
    var isActive: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if isActive {
            TimelineView(.animation(minimumInterval: reduceMotion ? 60 : 1.0 / 30.0)) { timeline in
                let progress = reduceMotion
                    ? 0
                    : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6
                let angle = Angle.degrees(progress * 360)
                let gradient = AngularGradient(
                    colors: [
                        FinFlowColor.brand.opacity(0.95),
                        FinFlowColor.brandSecondary.opacity(0.75),
                        .clear,
                        .clear,
                        FinFlowColor.brand.opacity(0.95)
                    ],
                    center: .center,
                    startAngle: angle,
                    endAngle: angle + .degrees(360)
                )
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(gradient, lineWidth: lineWidth)
                    .blur(radius: 1.6)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(gradient, lineWidth: lineWidth * 0.55)
                    )
                    .shadow(color: FinFlowColor.brand.opacity(0.30), radius: 12)
                    .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - Staggered spring entrance

private struct FFStaggeredAppearModifier: ViewModifier {
    let index: Int

    @State private var isVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// DEBUG-only simulator capture hook: renders sections immediately so a
    /// slow cold launch cannot leave a screenshot half-way through the stagger
    /// entrance. Never active in Release or in normal app launches.
    private var isInstantUISession: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["FINFLOW_DEBUG_INSTANT_UI"] == "1"
        #else
        false
        #endif
    }

    func body(content: Content) -> some View {
        let instant = reduceMotion || isInstantUISession

        content
            .opacity(isVisible || instant ? 1 : 0)
            .offset(y: isVisible || instant ? 0 : 10)
            .scaleEffect(isVisible || instant ? 1 : 0.992, anchor: .top)
            .onAppear {
                guard !isVisible else { return }
                if instant {
                    isVisible = true
                } else {
                    withAnimation(
                        .spring(response: 0.42, dampingFraction: 0.82)
                        .delay(Double(min(index, 8)) * 0.05)
                    ) {
                        isVisible = true
                    }
                }
            }
    }
}

extension View {
    /// Small spring entrance with a 55 ms cadence per item. Caps at 8 steps so
    /// long lists do not feel slow.
    func ffStaggeredAppear(_ index: Int) -> some View {
        modifier(FFStaggeredAppearModifier(index: index))
    }
}

// MARK: - Elastic expandable drawer panel

/// An inline drawer whose height snaps between two anchors. Dragging gives
/// rubber-band resistance; release chooses the anchor from translation and
/// predicted velocity, then settles with a damped spring.
struct FFElasticDrawer<Content: View>: View {
    @Binding var isExpanded: Bool
    let collapsedHeight: CGFloat
    let expandedHeight: CGFloat
    private let content: Content

    @State private var dragOffset: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        isExpanded: Binding<Bool>,
        collapsedHeight: CGFloat,
        expandedHeight: CGFloat,
        @ViewBuilder content: () -> Content
    ) {
        _isExpanded = isExpanded
        self.collapsedHeight = collapsedHeight
        self.expandedHeight = expandedHeight
        self.content = content()
    }

    private var restingHeight: CGFloat {
        isExpanded ? expandedHeight : collapsedHeight
    }

    var body: some View {
        let currentHeight = max(0, restingHeight - dragOffset)
        content
            .frame(maxWidth: .infinity, alignment: .top)
            .frame(height: currentHeight, alignment: .top)
            .clipped()
            .overlay(alignment: .bottom) {
                if !isExpanded {
                    LinearGradient(
                        colors: [.clear, FinFlowColor.background.opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 34)
                    .allowsHitTesting(false)
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        let raw = value.translation.height
                        // Downward over-pull is rubber-banded; upward pull stretches
                        // only a little, never past the expanded anchor.
                        let minOffset = collapsedHeight - expandedHeight
                        if raw > 0 {
                            dragOffset = min(raw, (expandedHeight - collapsedHeight) + 90)
                        } else {
                            dragOffset = max(raw * 0.35, min(minOffset, -20))
                        }
                    }
                    .onEnded { value in
                        let predicted = value.predictedEndTranslation.height
                        let targetExpanded: Bool
                        if abs(predicted) > 90 {
                            targetExpanded = predicted < 0
                        } else {
                            targetExpanded = value.translation.height < 0
                        }
                        withAnimation(reduceMotion ? nil : FinFlowMotion.drawer) {
                            isExpanded = targetExpanded
                            dragOffset = 0
                        }
                    }
            )
            .animation(reduceMotion ? nil : FinFlowMotion.drawer, value: isExpanded)
    }
}

// MARK: - Tap blank space to dismiss the keyboard

/// Installs one window-level tap recognizer so every current and future input
/// screen (pages, sheets and full-screen covers) dismisses the keyboard when
/// the user taps outside a text input. The recognizer never cancels touches,
/// so buttons, scrolling and link taps continue to work normally.
@MainActor
final class FinFlowKeyboardDismisser: NSObject, UIGestureRecognizerDelegate {
    static let shared = FinFlowKeyboardDismisser()

    private var installed = false
    private var observers: [NSObjectProtocol] = []
    private let recognizerName = "FinFlowKeyboardDismiss"

    func install() {
        guard !installed else {
            attachToConnectedWindows()
            return
        }
        installed = true

        let center = NotificationCenter.default
        let observer = center.addObserver(
            forName: UIWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let window = notification.object as? UIWindow else { return }
            Task { @MainActor [weak self] in
                self?.attach(to: window)
            }
        }
        observers.append(observer)
        attachToConnectedWindows()
    }

    private func attachToConnectedWindows() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                attach(to: window)
            }
        }
    }

    private func attach(to window: UIWindow) {
        guard window.gestureRecognizers?.contains(where: { $0.name == recognizerName }) != true else {
            return
        }
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        tap.name = recognizerName
        tap.cancelsTouchesInView = false
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        tap.delegate = self
        window.addGestureRecognizer(tap)
    }

    @objc private func handleTap() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        var candidate = touch.view
        while let view = candidate {
            if view is UITextField || view is UITextView || view is UISearchBar || view is UITextInput {
                return false
            }
            candidate = view.superview
        }
        return true
    }
}
