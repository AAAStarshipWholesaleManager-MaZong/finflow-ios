import SwiftUI

/// Apple-settings-style grouping without decorative cards. Rows sit directly on
/// the page background and are separated by hairlines.
struct ProfileSettingsSection<Content: View>: View {
    var title: String? = nil
    let content: () -> Content

    init(title: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(LocalizedStringKey(title))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .padding(.horizontal, 4)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                content()
            }
        }
    }
}

struct ProfileSettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(height: 0.5)
            .padding(.horizontal, 4)
            .accessibilityHidden(true)
    }
}

struct ProfileSettingsRow: View {
    enum Role {
        case normal
        case destructive
    }

    let title: String
    var value: String?
    var showsChevron: Bool = true
    var role: Role = .normal
    var identifier: String?
    let action: () -> Void

    var body: some View {
        Button {
            FinFlowHaptics.selection()
            action()
        } label: {
            HStack(spacing: 8) {
                Text(LocalizedStringKey(title))
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(role == .destructive ? FinFlowColor.expense : FinFlowColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: 8)

                if let value, !value.isEmpty {
                    Text(LocalizedStringKey(value))
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(FinFlowColor.textTertiary)
                }
            }
            .frame(minHeight: 52)
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier ?? "")
    }
}

/// Bottom-of-page sign-out control: a destructive red fill so it is clearly
/// separated from the neutral account and security rows above it.
struct ProfileSignOutButton: View {
    let action: () -> Void

    var body: some View {
        Button {
            FinFlowHaptics.selection()
            action()
        } label: {
            Text("退出登录")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    Color(hex: 0xC83E55),
                    in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                )
                .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous))
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
        .accessibilityIdentifier("profile.signOut")
    }
}
