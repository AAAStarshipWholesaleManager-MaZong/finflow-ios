import SwiftUI

// MARK: - Shared motion

/// The restrained FinFlow "breathing light": one brand mark, a 3-second
/// ease-in-out cycle, a small scale and opacity change. Reduce Motion keeps it
/// completely still. Every loading view uses this single animated element.
struct FinFlowBreathingMark: View {
    var size: CGFloat = 72

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathing = false

    var body: some View {
        Image("LaunchMark")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .scaleEffect(breathing && !reduceMotion ? 1.018 : 1)
            .opacity(breathing && !reduceMotion ? 0.82 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                    breathing = true
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Launch and session restoration

struct LaunchLoadingView: View {
    var body: some View {
        ZStack {
            Color(hex: 0x090C10)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                FinFlowBreathingMark(size: 88)
                Text("FinFlow")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.string("FinFlow 正在启动"))
        .preferredColorScheme(.dark)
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
