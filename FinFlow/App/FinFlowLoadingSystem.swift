import SwiftUI
import UIKit

// MARK: - Shared motion

/// The FinFlow "breathing light": a trimmed metallic mark in front of a cold
/// blue halo that swells and settles on a slow 2.6-second ease-in-out cycle.
/// The mark stays crisp while the light around it breathes, so the effect is
/// visible even at loading sizes. Reduce Motion keeps the halo completely
/// still. Every loading view and the authentication hero share this element.
struct FinFlowBreathingMark: View {
    var size: CGFloat = 72
    /// 0...1 multiplier for the halo's resting opacity. Authentication uses the
    /// default; compact loading surfaces can quiet it down.
    var glow: Double = 1
    /// Optional shared clock. When provided the breath phase is derived from
    /// it, so many instances at different sizes (launch, auth, lock, loading
    /// overlays) stay in phase and a handoff between them never jumps.
    var clock: TimeInterval? = nil
    /// Optional expanding ring. Once the launcher has finished its entrance,
    /// a soft ring swells out of the mark every couple of seconds.
    var showsPulseRing: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathing = false

    /// 0...1 breath position; 1 is the expanded/brighter end.
    private var breath: Double {
        if let clock {
            return 0.5 - 0.5 * cos(clock * 2 * Double.pi / 2.6)
        }
        return breathing ? 1 : 0
    }

    var body: some View {
        ZStack {
            halo
                .frame(width: size * 1.62, height: size * 1.62)
                .scaleEffect(reduceMotion ? 0.90 : 0.90 + 0.17 * breath)
                .opacity(reduceMotion ? 0.70 : 0.52 + 0.48 * breath)
                .blendMode(.plusLighter)
                .accessibilityHidden(true)

            if showsPulseRing, !reduceMotion, let clock {
                let cycle = (clock.truncatingRemainder(dividingBy: 2.6)) / 2.6
                Circle()
                    .stroke(
                        Color(hex: 0x9CD4FF).opacity(0.55 * (1 - cycle)),
                        style: StrokeStyle(lineWidth: 1.2, lineCap: .round)
                    )
                    .frame(width: size * 1.06, height: size * 1.06)
                    .scaleEffect(1 + cycle * 0.86)
                    .opacity(cycle < 0.04 ? cycle / 0.04 : 1)
                    .accessibilityHidden(true)
            }

            Image("FinFlowMark")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
                .scaleEffect(reduceMotion ? 1 : 1 + 0.032 * breath)
                .shadow(
                    color: Color(hex: 0x65C7FF).opacity(reduceMotion ? 0.16 : 0.16 + 0.16 * breath),
                    radius: size * 0.14
                )
                .accessibilityHidden(true)
        }
        .frame(width: size, height: size)
        .onAppear {
            guard clock == nil, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                breathing = true
            }
        }
    }

    private var halo: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        Color(hex: 0x3E8CFF).opacity(0.56 * glow),
                        Color(hex: 0x3FC6FF).opacity(0.22 * glow),
                        Color(hex: 0x2356D8).opacity(0.08 * glow),
                        .clear
                    ],
                    center: .center,
                    startRadius: size * 0.08,
                    endRadius: size * 0.78
                )
            )
            .blur(radius: size * 0.13)
    }
}

// MARK: - Launch and session restoration

/// Launch composition. The brand mark is NOT drawn here: the root coordinator
/// draws the single shared `FinFlowBreathingMark` above all phases and drives
/// its size/position from the launch composition into whichever screen follows.
/// This view only supplies the backdrop, the aperture light rules and the
/// wordmark that opens underneath the mark.
struct LaunchLoadingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var opened = false
    @State private var settled = false

    var body: some View {
        ZStack {
            Color(hex: 0x090C10)
                .ignoresSafeArea()

            RadialGradient(
                colors: [
                    Color(hex: 0x2F6FFF).opacity(0.30),
                    Color(hex: 0x36C6FF).opacity(0.10),
                    .clear
                ],
                center: UnitPoint(x: 0.5, y: 0.5),
                startRadius: 0,
                endRadius: 360
            )
            .ignoresSafeArea()
            .scaleEffect(opened ? 1.12 : 0.72)
            .opacity(opened ? 1 : 0)

            // Two soft "aperture" arcs open outwards before the mark settles.
            ZStack {
                Circle()
                    .trim(from: 0.10, to: 0.38)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color(hex: 0x9CD4FF).opacity(0.0),
                                Color(hex: 0x9CD4FF).opacity(0.75),
                                Color(hex: 0x4C8CFF).opacity(0.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
                    )
                    .frame(width: 218, height: 218)
                    .rotationEffect(.degrees(opened ? 55 : -18))
                    .scaleEffect(opened ? 1.38 : 0.62)
                    .opacity(opened && !settled ? 0.85 : 0)

                Circle()
                    .trim(from: 0.60, to: 0.88)
                    .stroke(
                        Color(hex: 0x5C9DFF).opacity(0.55),
                        style: StrokeStyle(lineWidth: 1.0, lineCap: .round)
                    )
                    .frame(width: 250, height: 250)
                    .rotationEffect(.degrees(opened ? -35 : 25))
                    .scaleEffect(opened ? 1.22 : 0.66)
                    .opacity(opened && !settled ? 0.55 : 0)

                // Left and right light rules pull apart from the centre.
                HStack(spacing: 22) {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [.clear, Color(hex: 0x9CD4FF).opacity(0.85)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: opened ? 96 : 0, height: 1.5)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0x9CD4FF).opacity(0.85), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: opened ? 96 : 0, height: 1.5)
                }
                .opacity(opened && !settled ? 1 : 0)
            }
            .frame(width: 330, height: 330)
            .offset(y: 34)

            // The wordmark sits under the shared mark. Its space is reserved
            // from the first frame so the mark's centre never moves.
            VStack(spacing: 0) {
                Color.clear
                    .frame(width: FinFlowBrandHandoff.launchSize, height: FinFlowBrandHandoff.launchSize)
                    .brandMarkAnchor(FinFlowBrandHandoff.launchSize)
                    .padding(.bottom, 14)

                Text("FinFlow")
                    .font(.system(size: 34, weight: .semibold))
                    .tracking(-0.6)
                    .foregroundStyle(.white)
                    .opacity(settled ? 1 : 0)
                    .offset(y: settled ? 0 : 12)
                    .scaleEffect(settled ? 1 : 0.94)

                Capsule()
                    .fill(Color(hex: 0x8FC2FF).opacity(0.58))
                    .frame(width: settled ? 28 : 0, height: 2)
                    .opacity(settled ? 1 : 0)
                    .padding(.top, 18)
            }
            .offset(y: 34)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.string("FinFlow 正在启动"))
        .preferredColorScheme(.dark)
        .task {
            guard !opened else { return }
            if reduceMotion {
                opened = true
                settled = true
                return
            }
            withAnimation(.easeInOut(duration: 0.72)) {
                opened = true
            }
            try? await Task.sleep(nanoseconds: 760_000_000)
            withAnimation(.spring(response: 0.64, dampingFraction: 0.80, blendDuration: 0.08)) {
                settled = true
            }
        }
    }
}

struct SessionRestorationView: View {
    var body: some View {
        ZStack {
            Color(hex: 0x090C10)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                FinFlowBreathingMark(size: 76)
                Text("正在恢复会话")
                    .font(FinFlowFont.label)
                    .foregroundStyle(.white.opacity(0.82))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.string("正在恢复会话"))
        .preferredColorScheme(.dark)
    }
}

// MARK: - Circular window reveal

/// A true diffusing transition for settings that change the whole interface
/// (appearance, language, profile background). The old window is snapshotted,
/// the change is applied underneath, and an expanding circle cuts the snapshot
/// away from the touched element's position.
@MainActor
final class FinFlowScreenReveal {
    static let shared = FinFlowScreenReveal()
    private var isActive = false
    private var activeController: UnlockRevealController?
    private init() {}

    var isRevealing: Bool { isActive }

    /// Circular reveal from the centre of the window, or from `origin`
    /// (window coordinates) so the new look grows from the tapped control.
    func perform(
        duration: CFTimeInterval = 0.64,
        from origin: CGPoint? = nil,
        changes: @escaping () -> Void
    ) {
        guard !isActive,
              !UIAccessibility.isReduceMotionEnabled,
              let window = Self.activeWindow(),
              let snapshot = window.snapshotView(afterScreenUpdates: false)
        else {
            changes()
            return
        }

        isActive = true
        snapshot.frame = window.bounds
        snapshot.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        snapshot.isUserInteractionEnabled = false
        window.addSubview(snapshot)

        changes()

        let center = origin ?? CGPoint(x: snapshot.bounds.midX, y: snapshot.bounds.midY)
        let corners = [
            CGPoint(x: 0, y: 0),
            CGPoint(x: snapshot.bounds.maxX, y: 0),
            CGPoint(x: 0, y: snapshot.bounds.maxY),
            CGPoint(x: snapshot.bounds.maxX, y: snapshot.bounds.maxY)
        ]
        let radius = corners.map { hypot($0.x - center.x, $0.y - center.y) }.max() ?? 800

        let mask = CAShapeLayer()
        mask.fillRule = .evenOdd
        mask.frame = snapshot.bounds
        mask.path = Self.donutPath(bounds: snapshot.bounds, holeRadius: 0, center: center).cgPath
        snapshot.layer.mask = mask

        let animation = CABasicAnimation(keyPath: "path")
        animation.fromValue = mask.path
        animation.toValue = Self.donutPath(bounds: snapshot.bounds, holeRadius: radius + 8, center: center).cgPath
        animation.duration = duration
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        mask.add(animation, forKey: "finflow.circleReveal")

        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.06) { [weak self, weak snapshot] in
            snapshot?.removeFromSuperview()
            self?.isActive = false
        }
    }

    private static func donutPath(bounds: CGRect, holeRadius: CGFloat, center: CGPoint) -> UIBezierPath {
        let path = UIBezierPath(rect: bounds)
        if holeRadius > 0 {
            path.append(
                UIBezierPath(
                    arcCenter: center,
                    radius: holeRadius,
                    startAngle: 0,
                    endAngle: .pi * 2,
                    clockwise: true
                )
            )
        }
        return path
    }

    // MARK: Shared-element unlock reveal

    /// Three-phase unlock / sign-in reveal:
    /// 1. snapshot + `applyChange` so the live shell is laid out underneath;
    /// 2. a light sheet grows from the shared mark's resting point while the
    ///    mark settles on top of it;
    /// 3. a circular hole blooms from the mark, cutting snapshot and sheet
    ///    away so the live shell shows through.
    func beginUnlockReveal(
        markOrigin: CGPoint? = nil,
        markSize: CGFloat = 96,
        markScale: CGFloat? = nil,
        applyChange: @escaping () -> Void,
        completion: (() -> Void)? = nil
    ) {
        guard !UIAccessibility.isReduceMotionEnabled,
              let window = Self.activeWindow()
        else {
            applyChange()
            completion?()
            return
        }
        // A second request while a reveal is already in flight must be ignored,
        // not applied immediately: applying it would swap the two screens under
        // an active animation and produce overlapping transitions.
        guard !isActive else {
            completion?()
            return
        }
        isActive = true
        let controller = UnlockRevealController(window: window)
        activeController = controller
        Task { @MainActor [weak self, weak controller] in
            guard let controller else { return }
            await controller.run(
                markOrigin: markOrigin,
                markSize: markSize,
                markScale: markScale,
                applyChange: applyChange
            )
            self?.activeController = nil
            self?.isActive = false
            completion?()
        }
    }

    private static func activeWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes
            .flatMap(\.windows)
            .filter {
                !$0.isHidden
                    && $0.alpha > 0.01
                    && $0.windowLevel.rawValue <= UIWindow.Level.alert.rawValue
            }
        if let key = windows.first(where: { $0.isKeyWindow }) {
            return key
        }
        return windows.max { $0.windowLevel.rawValue < $1.windowLevel.rawValue }
    }
}

/// Coordinator for the unlock / authentication-to-app reveal. See
/// `beginUnlockReveal` for the three phases.
@MainActor
private final class UnlockRevealController {
    private let window: UIWindow

    init(window: UIWindow) {
        self.window = window
    }

    func run(
        markOrigin: CGPoint?,
        markSize requestedSize: CGFloat,
        markScale requestedScale: CGFloat? = nil,
        applyChange: @escaping () -> Void
    ) async {
        let bounds = window.bounds
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let markSize = max(40, min(260, requestedSize))
        let origin = markOrigin ?? center
        let originScale = requestedScale ?? 1

        // Phase 1: freeze the current picture.
        let snapshot = UIView(frame: bounds)
        snapshot.backgroundColor = .clear
        snapshot.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        snapshot.isUserInteractionEnabled = false
        window.addSubview(snapshot)
        if let frozen = window.snapshotView(afterScreenUpdates: false) {
            frozen.frame = snapshot.bounds
            frozen.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            frozen.isUserInteractionEnabled = false
            snapshot.addSubview(frozen)
        }

        let overlay = UIView(frame: bounds)
        overlay.backgroundColor = .clear
        overlay.isUserInteractionEnabled = false
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        snapshot.addSubview(overlay)

        // Apply the real destination under the frozen picture, then let
        // SwiftUI commit the new shell before the animation starts.
        applyChange()
        await Task.yield()
        await Task.yield()
        try? await Task.sleep(nanoseconds: 60_000_000)

        // Phase 2: a document-like sheet grows from around the mark into the
        // full window with a slight overshoot, like a page being pulled out.
        let sheetLayer = CAShapeLayer()
        sheetLayer.fillColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.035, green: 0.047, blue: 0.063, alpha: 0.985)
                : UIColor(red: 0.957, green: 0.965, blue: 0.973, alpha: 0.985)
        }.cgColor
        sheetLayer.strokeColor = UIColor.white.withAlphaComponent(0.30).cgColor
        sheetLayer.lineWidth = 1
        sheetLayer.frame = bounds
        let fullPath = Self.documentPath(container: bounds, cornerRadius: 28)
        let startRect = CGRect(
            x: origin.x - markSize / 2,
            y: origin.y - markSize / 2,
            width: markSize,
            height: markSize
        ).insetBy(dx: 12, dy: 12)
        let startPath = Self.documentPath(container: startRect, cornerRadius: 20)
        let overshootPath = Self.documentPath(container: bounds.insetBy(dx: -6, dy: -6), cornerRadius: 30)
        sheetLayer.path = fullPath.cgPath
        overlay.layer.addSublayer(sheetLayer)

        let grow = CAKeyframeAnimation(keyPath: "path")
        grow.values = [startPath.cgPath, fullPath.cgPath, overshootPath.cgPath, fullPath.cgPath]
        grow.keyTimes = [0, 0.64, 0.84, 1]
        grow.duration = 0.98
        grow.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
        grow.isRemovedOnCompletion = false
        grow.fillMode = .forwards
        sheetLayer.add(grow, forKey: "finflow.sheetGrow")

        // The shared mark rides above the sheet. The frozen picture already
        // shows it wherever it was resting (lock/launch centre or auth
        // position); the floating copy starts exactly there and shrinks to
        // the centre of the sheet, so the eye stays on one object.
        let mark = UIView(frame: CGRect(
            x: center.x - markSize / 2,
            y: center.y - markSize / 2,
            width: markSize,
            height: markSize
        ))
        mark.backgroundColor = .clear
        mark.layer.shadowColor = UIColor(red: 0.37, green: 0.78, blue: 1.0, alpha: 1).cgColor
        mark.layer.shadowOpacity = 0.42
        mark.layer.shadowRadius = 18
        mark.layer.shadowOffset = .zero
        let imageView = UIImageView(image: UIImage(named: "FinFlowMark"))
        imageView.contentMode = .scaleAspectFit
        imageView.frame = mark.bounds
        mark.addSubview(imageView)
        window.addSubview(mark)

        let startCenter = origin
        let startScale = max(0.4, min(2.2, originScale))
        mark.center = startCenter
        mark.transform = CGAffineTransform(scaleX: startScale, y: startScale)
        UIView.animate(
            withDuration: 0.95,
            delay: 0,
            usingSpringWithDamping: 0.78,
            initialSpringVelocity: 0.3,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            mark.center = center
            mark.transform = .identity
        }

        try? await Task.sleep(nanoseconds: 1_120_000_000)

        // Phase 3: a circular opening blooms from the mark, cutting away the
        // sheet and the snapshot so the live shell underneath is revealed.
        let holeLayer = CAShapeLayer()
        holeLayer.frame = bounds
        holeLayer.fillRule = .evenOdd
        let startHole = Self.donutPath(
            bounds: bounds,
            center: center,
            holeRadius: max(2, markSize / 2 - 6)
        )
        let maxRadius = hypot(bounds.midX, bounds.midY) + 40
        let endHole = Self.donutPath(bounds: bounds, center: center, holeRadius: maxRadius)
        holeLayer.path = endHole.cgPath
        // Mask the whole frozen picture (old screen + growing sheet). As the
        // hole expands it cuts both away and exposes the live shell below.
        snapshot.layer.mask = holeLayer

        let bloom = CAKeyframeAnimation(keyPath: "path")
        bloom.values = [startHole.cgPath, endHole.cgPath]
        bloom.keyTimes = [0, 1]
        bloom.duration = 0.88
        bloom.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
        bloom.isRemovedOnCompletion = false
        bloom.fillMode = .forwards
        holeLayer.add(bloom, forKey: "finflow.holeBloom")

        UIView.animate(
            withDuration: 0.72,
            delay: 0.05,
            options: [.curveEaseInOut, .allowUserInteraction]
        ) {
            mark.transform = CGAffineTransform(scaleX: 0.36, y: 0.36)
                .translatedBy(x: 0, y: -bounds.height / 3.4)
            mark.alpha = 0
        }

        try? await Task.sleep(nanoseconds: 900_000_000)
        snapshot.removeFromSuperview()
        mark.removeFromSuperview()
    }

    // MARK: Geometry

    private static func documentPath(container: CGRect, cornerRadius: CGFloat) -> UIBezierPath {
        let radius = max(0, min(cornerRadius, min(container.width, container.height) / 2))
        let path = UIBezierPath()
        path.move(to: CGPoint(x: container.minX + radius, y: container.minY))
        path.addLine(to: CGPoint(x: container.maxX - radius, y: container.minY))
        path.addQuadCurve(
            to: CGPoint(x: container.maxX, y: container.minY + radius),
            controlPoint: CGPoint(x: container.maxX, y: container.minY)
        )
        path.addLine(to: CGPoint(x: container.maxX, y: container.maxY - radius))
        path.addQuadCurve(
            to: CGPoint(x: container.maxX - radius, y: container.maxY),
            controlPoint: CGPoint(x: container.maxX, y: container.maxY)
        )
        path.addLine(to: CGPoint(x: container.minX + radius, y: container.maxY))
        path.addQuadCurve(
            to: CGPoint(x: container.minX, y: container.maxY - radius),
            controlPoint: CGPoint(x: container.minX, y: container.maxY)
        )
        path.addLine(to: CGPoint(x: container.minX, y: container.minY + radius))
        path.addQuadCurve(
            to: CGPoint(x: container.minX + radius, y: container.minY),
            controlPoint: CGPoint(x: container.minX, y: container.minY)
        )
        path.close()
        return path
    }

    private static func donutPath(bounds: CGRect, center: CGPoint, holeRadius: CGFloat) -> UIBezierPath {
        let path = UIBezierPath(rect: bounds.insetBy(dx: -2, dy: -2))
        if holeRadius > 0 {
            path.append(
                UIBezierPath(
                    arcCenter: center,
                    radius: holeRadius,
                    startAngle: 0,
                    endAngle: .pi * 2,
                    clockwise: true
                )
            )
        }
        return path
    }
}

// MARK: - Inline button loaders

struct EmailSendingView: View {
    var tint: Color = FinFlowColor.onBrand

    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
                .tint(tint)
            Text("正在发送验证码")
                .font(FinFlowFont.strong)
        }
        .foregroundStyle(tint)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.string("正在发送验证码"))
    }
}

// MARK: - Overlays over a live screen

private struct FinFlowLoadingOverlay: View {
    let title: String
    var markSize: CGFloat = 64

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var orbit = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            Color(hex: 0x05070B)
                .opacity(0.48)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        .frame(width: markSize + 34, height: markSize + 34)

                    if !reduceMotion {
                        Circle()
                            .trim(from: 0.02, to: 0.30)
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color(hex: 0x8FC2FF).opacity(0.95),
                                        Color(hex: 0x8FC2FF).opacity(0.10)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
                            )
                            .frame(width: markSize + 34, height: markSize + 34)
                            .rotationEffect(.degrees(orbit ? 360 : 0))

                        Circle()
                            .trim(from: 0.02, to: 0.16)
                            .stroke(
                                Color(hex: 0x6FE3FF).opacity(0.55),
                                style: StrokeStyle(lineWidth: 1.2, lineCap: .round)
                            )
                            .frame(width: markSize + 48, height: markSize + 48)
                            .rotationEffect(.degrees(orbit ? -360 : 0))
                    }

                    FinFlowBreathingMark(size: markSize)
                }
                .frame(width: markSize + 52, height: markSize + 52)

                Text(LocalizedStringKey(title))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.94))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 26)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Color(hex: 0x0A0F16).opacity(0.90))
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.18),
                                Color.white.opacity(0.03),
                                Color(hex: 0x6FAEFF).opacity(0.22)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
            }
            .shadow(color: Color.black.opacity(0.36), radius: 32, y: 14)
            .scaleEffect(appeared ? 1 : 0.86)
            .opacity(appeared ? 1 : 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isModal)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
        .onAppear {
            guard !appeared else { return }
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.52, dampingFraction: 0.82, blendDuration: 0.08)) {
                    appeared = true
                }
                withAnimation(.linear(duration: 2.8).repeatForever(autoreverses: false)) {
                    orbit = true
                }
            }
        }
    }
}

struct EmailVerificationLoadingView: View {
    var body: some View {
        FinFlowLoadingOverlay(title: "正在验证验证码")
    }
}

struct BiometricAuthenticationView: View {
    var body: some View {
        FinFlowLoadingOverlay(title: "正在验证身份")
    }
}

struct CloudSyncLoadingView: View {
    var body: some View {
        FinFlowLoadingOverlay(title: "正在同步账户资料")
    }
}

struct ProfileSavingView: View {
    var body: some View {
        FinFlowLoadingOverlay(title: "正在保存个人资料")
    }
}
