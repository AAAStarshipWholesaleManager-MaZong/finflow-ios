import SwiftData
import SwiftUI

private enum ProfileSheet: String, Identifiable {
    case editProfile
    case accounts
    case planning
    case categories
    case appearance
    case language
    case currency
    case faceID
    case security
    case about

    var id: String { rawValue }
}

/// Personal Space. Four quiet groups on a cold-white background: identity,
/// financial management, preferences and security. There is no local database
/// or developer status anywhere on this page.
struct ProfileView: View {
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    @AppStorage("finflow.appearance") private var appearanceRaw = FinFlowAppearance.system.rawValue
    @Environment(FinFlowSession.self) private var session
    @Environment(FinFlowBiometricAuth.self) private var biometric
    @Environment(\.locale) private var locale
    @State private var activeSheet: ProfileSheet?
    @State private var showSignOutConfirm = false

    var body: some View {
        NavigationStack {
            FFHeaderlessPage(contentSpacing: 26) {
                Text("我的")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(FinFlowColor.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("profile.title")
                    .ffStaggeredAppear(0)

                ProfileSettingsSection {
                    profileHeader
                }
                .ffStaggeredAppear(1)

                ProfileSettingsSection(title: "财务管理") {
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
                }

                .ffStaggeredAppear(2)

                ProfileSettingsSection(title: "偏好设置") {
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
                }

                .ffStaggeredAppear(3)

                ProfileSettingsSection(title: "安全与隐私") {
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

                .ffStaggeredAppear(4)

                ProfileSignOutButton {
                    showSignOutConfirm = true
                }
                .padding(.top, 2)
                .ffStaggeredAppear(5)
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
            case .appearance:
                AppearanceSettingsView()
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

    private var profileHeader: some View {
        Button {
            FinFlowHaptics.selection()
            activeSheet = .editProfile
        } label: {
            HStack(spacing: 14) {
                FinFlowAvatarView(
                    fileName: profiles.first?.avatarFileName,
                    fallbackInitial: avatarInitial,
                    size: 60
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(displayName)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(FinFlowColor.ink)
                        .lineLimit(1)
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
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profile.edit")
        .accessibilityLabel(L10n.string("编辑个人资料"))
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
