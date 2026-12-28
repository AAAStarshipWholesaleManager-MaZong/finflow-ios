import SwiftUI

/// Logged-out Profile. It mirrors the signed-in Personal Space exactly: the
/// same centered avatar over the semicircular arch, the same flowing-line
/// background and glass cards. Only account-bound actions route to login /
/// registration; local preferences stay usable before signing in.
struct GuestProfileView: View {
    let onLogin: () -> Void
    let onCreateAccount: () -> Void

    @AppStorage("finflow.appearance") private var appearanceRaw = FinFlowAppearance.system.rawValue
    @AppStorage(FinFlowProfileBackground.storageKey) private var backgroundData: Data?
    @Environment(\.locale) private var locale
    @State private var activeSheet: GuestProfileSheet?

    var body: some View {
        NavigationStack {
            ZStack {
                ProfileFlowBackground(imageData: backgroundData)

                ScrollView {
                    VStack(spacing: 20) {
                        archHeader
                            .ffStaggeredAppear(0)

                        sectionCard(title: "财务管理") {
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
                            ProfileSettingsDivider()
                            ProfileSettingsRow(
                                title: "消费自动记录",
                                value: "登录后设置",
                                identifier: "guestProfile.autoRecord",
                                action: onLogin
                            )
                        }
                        .ffStaggeredAppear(1)

                        sectionCard(title: "偏好设置") {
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
                            ProfileSettingsDivider()
                            ProfileSettingsRow(
                                title: "我的背景",
                                value: backgroundData == nil ? "流动" : "自选图片",
                                identifier: "guestProfile.background"
                            ) {
                                activeSheet = .background
                            }
                        }
                        .ffStaggeredAppear(2)

                        sectionCard(title: "安全与隐私") {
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
                        .ffStaggeredAppear(3)
                    }
                    .padding(.horizontal, FinFlowLayout.pageHorizontal)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    Color.clear
                        .frame(height: FinFlowLayout.contentBottomInset)
                        .accessibilityHidden(true)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .appearance:
                AppearanceSettingsView()
            case .language:
                LanguageSettingsView()
            case .background:
                ProfileBackgroundSettingsView()
            case .about:
                AboutFinFlowView()
            }
        }
    }

    // MARK: Identity — identical geometry to ProfileView

    private var archHeader: some View {
        ZStack(alignment: .top) {
            ProfileArchPanel {
                VStack(spacing: 8) {
                    Text("访客")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(FinFlowColor.ink)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("guestProfile.title")

                    Text("未登录")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(FinFlowColor.textSecondary)

                    HStack(spacing: 10) {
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
                    .padding(.top, 8)
                }
                .padding(.top, 74)
                .padding(.horizontal, 24)
                .padding(.bottom, 30)
                .frame(maxWidth: .infinity)
            }
            .padding(.top, 54)

            Button {
                FinFlowHaptics.selection()
                onLogin()
            } label: {
                FinFlowAvatarView(
                    fileName: nil,
                    fallbackInitial: "访",
                    size: 108
                )
                .overlay {
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.95), Color(hex: 0x8FC2FF).opacity(0.55)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 3
                        )
                }
                .shadow(color: Color.black.opacity(0.22), radius: 16, y: 8)
                .shadow(color: Color(hex: 0x5E9EFF).opacity(0.32), radius: 24)
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.95))
            .accessibilityIdentifier("guestProfile.identity")
            .accessibilityLabel(L10n.string("登录"))
        }
        .padding(.top, 6)
    }

    private func sectionCard<Content: View>(
        title: String,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        ProfileSettingsSection(title: title) {
            VStack(spacing: 0) {
                content()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.50),
                                Color.white.opacity(0.08),
                                Color(hex: 0x8FC2FF).opacity(0.22)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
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
    case background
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
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(FinFlowColor.onBrand)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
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
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(FinFlowColor.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    FinFlowColor.surface.opacity(0.9),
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
