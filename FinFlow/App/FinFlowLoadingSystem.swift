import SwiftUI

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
    @State private var revealed = false

    var body: some View {
        ZStack {
            Color(hex: 0x090C10)
                .ignoresSafeArea()

            RadialGradient(
                colors: [
                    Color(hex: 0x2F6FFF).opacity(0.26),
                    Color(hex: 0x36C6FF).opacity(0.07),
                    .clear
                ],
                center: UnitPoint(x: 0.5, y: 0.43),
                startRadius: 0,
                endRadius: 340
            )
            .ignoresSafeArea()
            .opacity(revealed ? 1 : 0)

            VStack(spacing: 0) {
                FinFlowBreathingMark(size: 124)
                    .scaleEffect(revealed ? 1 : 0.66)
                    .padding(.bottom, 14)

                Text("FinFlow")
                    .font(.system(size: 34, weight: .semibold))
                    .tracking(-0.6)
                    .foregroundStyle(.white)
                    .opacity(revealed ? 1 : 0)
                    .offset(y: revealed ? 0 : 10)

                Capsule()
                    .fill(Color(hex: 0x8FC2FF).opacity(0.55))
                    .frame(width: revealed ? 24 : 0, height: 2)
                    .opacity(revealed ? 1 : 0)
                    .padding(.top, 18)
            }
            // Keep the mark centred where the static launch image sat while
            // the wordmark and rule open up underneath it.
            .offset(y: 34)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.string("FinFlow 正在启动"))
        .preferredColorScheme(.dark)
        .onAppear {
            guard !revealed else { return }
            if reduceMotion {
                revealed = true
            } else {
                withAnimation(.spring(response: 0.68, dampingFraction: 0.82, blendDuration: 0.08)) {
                    revealed = true
                }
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
    var markSize: CGFloat = 58

    var body: some View {
        ZStack {
            Color.black.opacity(0.46)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                FinFlowBreathingMark(size: markSize)
                Text(LocalizedStringKey(title))
                    .font(FinFlowFont.label)
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 26)
            .background(
                Color(hex: 0x101318).opacity(0.96),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.7)
            }
            .shadow(color: Color.black.opacity(0.28), radius: 24, y: 10)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isModal)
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
