import SwiftData
import SwiftUI

private enum ProfileSheet: String, Identifiable {
    case editProfile
    case accounts
    case planning
    case categories
    case autoRecord
    case appearance
    case background
    case language
    case currency
    case faceID
    case security
    case about

    var id: String { rawValue }
}

/// Personal Space. A centered avatar sits over a semicircular glass board that
/// flows into the settings groups below, all drawn over a slowly moving light
/// background (or the user's own photo). Four quiet groups: identity, financial
/// management, preferences and security.
struct ProfileView: View {
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    @AppStorage("finflow.appearance") private var appearanceRaw = FinFlowAppearance.system.rawValue
    @AppStorage(FinFlowProfileBackground.storageKey) private var backgroundData: Data?
    @Environment(FinFlowSession.self) private var session
    @Environment(FinFlowBiometricAuth.self) private var biometric
    @Environment(\.locale) private var locale
    @State private var activeSheet: ProfileSheet?
    @State private var showSignOutConfirm = false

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
                                identifier: "profile.accounts"
                            ) {
                                activeSheet = .accounts
                            }
                            ProfileSettingsDivider()
                            ProfileSettingsRow(
                                title: "预算与储蓄目标",
                                identifier: "profile.planning"
                            ) {
                                activeSheet = .planning
                            }
                            ProfileSettingsDivider()
                            ProfileSettingsRow(
                                title: "分类管理",
                                identifier: "profile.categories"
                            ) {
                                activeSheet = .categories
                            }
                            ProfileSettingsDivider()
                            ProfileSettingsRow(
                                title: "消费自动记录",
                                value: "尾号与钱包",
                                identifier: "profile.autoRecord"
                            ) {
                                activeSheet = .autoRecord
                            }
                        }
                        .ffStaggeredAppear(1)

                        sectionCard(title: "偏好设置") {
                            ProfileSettingsRow(
                                title: "语言与地区",
                                value: languageTitle,
                                identifier: "profile.language"
                            ) {
                                activeSheet = .language
                            }
                            ProfileSettingsDivider()
                            ProfileSettingsRow(
                                title: "报表货币",
                                value: reportCurrency,
                                identifier: "profile.currency"
                            ) {
                                activeSheet = .currency
                            }
                            ProfileSettingsDivider()
                            ProfileSettingsRow(
                                title: "外观",
                                value: appearanceTitle,
                                identifier: "profile.appearance"
                            ) {
                                activeSheet = .appearance
                            }
                            ProfileSettingsDivider()
                            ProfileSettingsRow(
                                title: "我的背景",
                                value: backgroundData == nil ? "流动" : "自选图片",
                                identifier: "profile.background"
                            ) {
                                activeSheet = .background
                            }
                        }
                        .ffStaggeredAppear(2)

                        sectionCard(title: "安全与隐私") {
                            ProfileSettingsRow(
                                title: biometric.label,
                                value: biometric.isEnabled ? "已开启" : "未开启",
                                identifier: "profile.faceID"
                            ) {
                                activeSheet = .faceID
                            }
                            ProfileSettingsDivider()
                            ProfileSettingsRow(
                                title: "隐私与账户安全",
                                identifier: "profile.security"
                            ) {
                                activeSheet = .security
                            }
                            ProfileSettingsDivider()
                            ProfileSettingsRow(
                                title: "关于 FinFlow",
                                value: appVersion,
                                identifier: "profile.about"
                            ) {
                                activeSheet = .about
                            }
                        }
                        .ffStaggeredAppear(3)

                        ProfileSignOutButton {
                            showSignOutConfirm = true
                        }
                        .padding(.top, 2)
                        .ffStaggeredAppear(4)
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
            case .editProfile:
                EditProfileView()
            case .accounts:
                WalletView()
            case .planning:
                PlanningHubView()
            case .categories:
                CategoryManagementView()
            case .autoRecord:
                AutoRecordSettingsView()
            case .appearance:
                AppearanceSettingsView()
            case .background:
                ProfileBackgroundSettingsView()
            case .language:
                LanguageSettingsView()
            case .currency:
                CurrencySettingsView()
            case .faceID:
                FaceIDSettingsView(session: session, biometric: biometric)
            case .security:
                AccountSecurityView()
            case .about:
                AboutFinFlowView()
            }
        }
        .confirmationDialog(
            "退出登录",
            isPresented: $showSignOutConfirm,
            titleVisibility: .visible
        ) {
            Button("退出登录", role: .destructive) {
                FinFlowHaptics.selection()
                session.signOut()
            }
            Button("取消", role: .cancel) {}
        }
        .task {
            #if DEBUG
            if let raw = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_PROFILE_SHEET"] {
                let mapped: ProfileSheet?
                switch raw {
                case "budgets", "goals": mapped = .planning
                default: mapped = ProfileSheet(rawValue: raw)
                }
                if let mapped {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    activeSheet = mapped
                }
            }
            #endif
        }
    }

    // MARK: Identity

    /// Centered avatar over a semicircular glass board. The arch is a real
    /// half-circle top edge; the name, email and edit control sit inside it.
    private var archHeader: some View {
        ZStack(alignment: .top) {
            ProfileArchPanel {
                VStack(spacing: 8) {
                    Text(displayName)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(FinFlowColor.ink)
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("profile.title")

                    if let email = session.signedInEmail, !email.isEmpty {
                        HStack(spacing: 6) {
                            Text(email)
                                .font(.system(size: 15, weight: .regular))
                                .foregroundStyle(FinFlowColor.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if session.emailVerified {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(FinFlowColor.brandInk)
                                    .accessibilityLabel(L10n.string("已验证"))
                            } else {
                                Text("未验证")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(FinFlowColor.textTertiary)
                            }
                        }
                    }

                    Button {
                        FinFlowHaptics.selection()
                        activeSheet = .editProfile
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "pencil")
                                .font(.system(size: 12, weight: .semibold))
                            Text("编辑资料")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundStyle(FinFlowColor.ink)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(0.14))
                        )
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8)
                        }
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.95))
                    .accessibilityIdentifier("profile.edit")
                    .padding(.top, 6)
                }
                .padding(.top, 74)
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity)
            }
            .padding(.top, 54)

            Button {
                FinFlowHaptics.selection()
                activeSheet = .editProfile
            } label: {
                FinFlowAvatarView(
                    fileName: profiles.first?.avatarFileName,
                    fallbackInitial: avatarInitial,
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
            .accessibilityIdentifier("profile.avatar")
            .accessibilityLabel(L10n.string("编辑个人资料"))
        }
        .padding(.top, 6)
    }

    // MARK: Section cards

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

    // MARK: Derived data

    private var displayName: String {
        let trimmed = profiles.first?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty { return trimmed }
        let nickname = session.signedInNickname?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return nickname.isEmpty ? L10n.string("朋友") : nickname
    }

    private var avatarInitial: String {
        String(displayName.prefix(1))
    }

    private var reportCurrency: String {
        let code = profiles.first?.currencyCode.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return code.isEmpty ? "CNY" : code.uppercased()
    }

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

// MARK: - Planning hub

private enum PlanningSheet: String, Identifiable {
    case budgets
    case goals

    var id: String { rawValue }
}

/// One profile entry for the two planning tools, each still presented by its
/// own full-featured management sheet.
struct PlanningHubView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var activeSheet: PlanningSheet?

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowColor.groupedBackground.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 0) {
                        ProfileSettingsRow(
                            title: "预算",
                            identifier: "planning.budgets"
                        ) {
                            activeSheet = .budgets
                        }
                        ProfileSettingsDivider()
                        ProfileSettingsRow(
                            title: "储蓄目标",
                            identifier: "planning.goals"
                        ) {
                            activeSheet = .goals
                        }
                    }
                    .padding(.horizontal, FinFlowLayout.pageHorizontal)
                    .padding(.top, FinFlowSpacing.md)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("预算与储蓄目标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("planning.done")
                }
            }
        }
        .presentationBackground(FinFlowColor.groupedBackground)
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .budgets:
                BudgetsView()
            case .goals:
                SavingsGoalsView()
            }
        }
    }
}
