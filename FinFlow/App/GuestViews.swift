import SwiftUI

/// Logged-out Home: no balances, assets, transactions, budgets or charts are
/// queried or rendered. Only the login and registration entry points remain.
struct GuestHomeView: View {
    let onLogin: () -> Void
    let onCreateAccount: () -> Void

    var body: some View {
        NavigationStack {
            FFHeaderlessPage(contentSpacing: 24) {
                VStack(spacing: 18) {
                    Image("LaunchMark")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 88, height: 88)
                        .accessibilityHidden(true)

                    Text("FinFlow")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(FinFlowColor.ink)

                    Text("登录后查看你的财务空间")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .multilineTextAlignment(.center)

                    VStack(spacing: 12) {
                        GuestPrimaryButton(title: "登录", identifier: "guest.login", action: onLogin)
                        GuestSecondaryButton(title: "创建账户", identifier: "guest.register", action: onCreateAccount)
                    }
                    .padding(.top, 10)
                }
                .frame(maxWidth: 360)
                .frame(maxWidth: .infinity)
                .padding(.top, 140)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

/// Logged-out Bills and Statistics placeholders. They carry no personal data.
struct GuestEmptyView: View {
    let title: String
    let message: String
    let symbol: String
    let onLogin: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowBackground()

                VStack(spacing: 14) {
                    Image(systemName: symbol)
                        .font(.system(size: 38, weight: .regular))
                        .foregroundStyle(FinFlowColor.textTertiary)
                        .accessibilityHidden(true)

                    Text(LocalizedStringKey(title))
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(FinFlowColor.ink)
                        .accessibilityAddTraits(.isHeader)

                    Text(LocalizedStringKey(message))
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .multilineTextAlignment(.center)

                    GuestPrimaryButton(title: "登录", identifier: "guest.login", action: onLogin)
                        .frame(maxWidth: 320)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 24)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

/// Logged-out Profile: only a login / registration entry, no account or ledger
/// status. It stays inside the normal navigation shell.
struct GuestProfileView: View {
    let onLogin: () -> Void
    let onCreateAccount: () -> Void

    var body: some View {
        NavigationStack {
            FFHeaderlessPage(contentSpacing: 24) {
                Text("我的")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(FinFlowColor.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("guestProfile.title")

                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(FinFlowColor.surfaceMuted)
                            .frame(width: 76, height: 76)
                        Image(systemName: "person.fill")
                            .font(.system(size: 30, weight: .regular))
                            .foregroundStyle(FinFlowColor.textTertiary)
                    }
                    .accessibilityHidden(true)

                    VStack(spacing: 12) {
                        GuestPrimaryButton(title: "登录", identifier: "guestProfile.login", action: onLogin)
                        GuestSecondaryButton(title: "创建账户", identifier: "guestProfile.register", action: onCreateAccount)
                    }
                    .padding(.top, 8)
                }
                .frame(maxWidth: 360)
                .frame(maxWidth: .infinity)
                .padding(.top, 72)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

private struct GuestPrimaryButton: View {
    let title: String
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button {
            FinFlowHaptics.selection()
            action()
        } label: {
            Text(LocalizedStringKey(title))
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.onBrand)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    FinFlowColor.brand,
                    in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                )
                .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous))
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
        .accessibilityIdentifier(identifier)
    }
}

private struct GuestSecondaryButton: View {
    let title: String
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button {
            FinFlowHaptics.selection()
            action()
        } label: {
            Text(LocalizedStringKey(title))
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    FinFlowColor.surface,
                    in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        .strokeBorder(FinFlowColor.hairline, lineWidth: 0.7)
                }
                .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous))
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
        .accessibilityIdentifier(identifier)
    }
}
