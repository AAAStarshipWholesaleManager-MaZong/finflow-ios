import SwiftUI

/// Logged-out Profile. It keeps the real Personal Space layout instead of
/// replacing the page with a single login prompt: the identity, financial and
/// security rows are all visible as empty boxes, while account-bound actions
/// lead to the email flow. Local preferences (language, appearance, About)
/// remain usable before signing in.
struct GuestProfileView: View {
    let onLogin: () -> Void
    let onCreateAccount: () -> Void

    @AppStorage("finflow.appearance") private var appearanceRaw = FinFlowAppearance.system.rawValue
    @Environment(\.locale) private var locale
    @State private var activeSheet: GuestProfileSheet?

    var body: some View {
        NavigationStack {
            FFHeaderlessPage(contentSpacing: 26) {
                Text("我的")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(FinFlowColor.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("guestProfile.title")
                    .ffStaggeredAppear(0)

                ProfileSettingsSection {
                    identityRow
                    ProfileSettingsDivider()
                    HStack(spacing: FinFlowSpacing.sm) {
                        GuestPrimaryButton(
                            title: "登录",
                            identifier: "guestProfile.login",
                            action: onLogin
                        )
                        GuestSecondaryButton(
                            title: "创建账户",
                            identifier: "guestProfile.register",
                            action: onCreateAccount
                        )
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, FinFlowSpacing.sm)
                    .padding(.bottom, FinFlowSpacing.xxs)
                }
                .ffStaggeredAppear(1)

                ProfileSettingsSection(title: "财务管理") {
                    ProfileSettingsRow(
                        title: "我的账户",
                        identifier: "guestProfile.accounts",
                        action: onLogin
                    )
                    ProfileSettingsDivider()
                    ProfileSettingsRow(
                        title: "预算与储蓄目标",
                        identifier: "guestProfile.planning",
                        action: onLogin
                    )
                    ProfileSettingsDivider()
                    ProfileSettingsRow(
                        title: "分类管理",
                        identifier: "guestProfile.categories",
                        action: onLogin
                    )
                }
                .ffStaggeredAppear(2)

                ProfileSettingsSection(title: "偏好设置") {
                    ProfileSettingsRow(
                        title: "语言与地区",
                        value: languageTitle,
                        identifier: "guestProfile.language"
                    ) {
                        activeSheet = .language
                    }
                    ProfileSettingsDivider()
                    ProfileSettingsRow(
                        title: "报表货币",
                        value: "—",
                        identifier: "guestProfile.currency",
                        action: onLogin
                    )
                    ProfileSettingsDivider()
                    ProfileSettingsRow(
                        title: "外观",
                        value: appearanceTitle,
                        identifier: "guestProfile.appearance"
                    ) {
                        activeSheet = .appearance
                    }
                }
                .ffStaggeredAppear(3)

                ProfileSettingsSection(title: "安全与隐私") {
                    ProfileSettingsRow(
                        title: "Face ID",
                        identifier: "guestProfile.faceID",
                        action: onLogin
                    )
                    ProfileSettingsDivider()
                    ProfileSettingsRow(
                        title: "隐私与账户安全",
                        identifier: "guestProfile.security",
                        action: onLogin
                    )
                    ProfileSettingsDivider()
                    ProfileSettingsRow(
                        title: "关于 FinFlow",
                        value: appVersion,
                        identifier: "guestProfile.about"
                    ) {
                        activeSheet = .about
                    }
                }
                .ffStaggeredAppear(4)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .appearance:
                AppearanceSettingsView()
            case .language:
                LanguageSettingsView()
            case .about:
                AboutFinFlowView()
            }
        }
    }

    // MARK: Identity

    private var identityRow: some View {
        Button {
            FinFlowHaptics.selection()
            onLogin()
        } label: {
            HStack(spacing: FinFlowLayout.groupSpacing) {
                FinFlowAvatarView(
                    fileName: nil,
                    fallbackInitial: "访",
                    size: 60
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text("访客")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(FinFlowColor.ink)
                    Text("未登录")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(FinFlowColor.textSecondary)
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("guestProfile.identity")
    }

    // MARK: Derived values

    private var appearanceTitle: String {
        FinFlowAppearance(rawValue: appearanceRaw)?.title ?? "跟随系统"
    }

    private var languageTitle: String {
        let language = FinFlowLanguage.stored
        return L10n.string(language.displayName, locale: locale)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }
}

private enum GuestProfileSheet: String, Identifiable {
    case appearance
    case language
    case about

    var id: String { rawValue }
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
