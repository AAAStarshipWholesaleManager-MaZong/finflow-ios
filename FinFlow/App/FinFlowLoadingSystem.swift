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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathing = false

    var body: some View {
        ZStack {
            halo
                .frame(width: size * 1.62, height: size * 1.62)
                .scaleEffect(breathing && !reduceMotion ? 1.07 : 0.90)
                .opacity(breathing && !reduceMotion ? 1 : 0.52)
                .blendMode(.plusLighter)
                .accessibilityHidden(true)

            Image("FinFlowMark")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
                .scaleEffect(breathing && !reduceMotion ? 1.032 : 1)
                .shadow(
                    color: Color(hex: 0x65C7FF).opacity(breathing && !reduceMotion ? 0.32 : 0.16),
                    radius: size * 0.14
                )
                .accessibilityHidden(true)
        }
        .frame(width: size, height: size)
        .onAppear {
            guard !reduceMotion else { return }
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

            VStack(spacing: 0) {
                FinFlowBreathingMark(size: 124)
                    .scaleEffect(settled ? 1 : (opened ? 1.32 : 1.0))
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
            // Keep the mark centred where the static launch image sat while
            // the wordmark and rule open up underneath it.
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
/// (appearance, language). The old window is snapshotted, the change is applied
/// underneath, and an expanding circle cuts the snapshot away from the centre.
/// This gives a real reveal from the current screen instead of a cross-dissolve.
@MainActor
final class FinFlowScreenReveal {
    static let shared = FinFlowScreenReveal()
    private var isActive = false
    private init() {}

    var isRevealing: Bool { isActive }

    func perform(duration: CFTimeInterval = 0.64, changes: @escaping () -> Void) {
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

        let center = CGPoint(x: snapshot.bounds.midX, y: snapshot.bounds.midY)
        let radius = max(snapshot.bounds.width, snapshot.bounds.height) * 1.15
        let finalPath = UIBezierPath(rect: snapshot.bounds)
        finalPath.append(
            UIBezierPath(
                arcCenter: center,
                radius: radius + 4,
                startAngle: 0,
                endAngle: .pi * 2,
                clockwise: true
            )
        )

        let mask = CAShapeLayer()
        mask.fillRule = .evenOdd
        mask.path = finalPath.cgPath
        snapshot.layer.mask = mask

        let animation = CABasicAnimation(keyPath: "path")
        animation.fromValue = UIBezierPath(rect: snapshot.bounds).cgPath
        animation.toValue = finalPath.cgPath
        animation.duration = duration
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        mask.add(animation, forKey: "finflow.circleReveal")

        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.06) { [weak self, weak snapshot] in
            snapshot?.removeFromSuperview()
            self?.isActive = false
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
