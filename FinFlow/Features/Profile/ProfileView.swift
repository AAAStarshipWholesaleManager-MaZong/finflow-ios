import SwiftData
import SwiftUI

private enum ProfileSheet: String, Identifiable {
    case accounts
    case budgets
    case goals
    case categories
    case appearance
    case language
    case faceID
    case localAccount
    case connections
    case export
    case privacy

    var id: String { rawValue }
}

/// Personal account centre. The local ledger identity is deliberately separate
/// from a future cloud login; this build shows the local state honestly.
struct ProfileView: View {
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \SavingsGoal.createdAt, order: .reverse) private var goals: [SavingsGoal]
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    @AppStorage("finflow.hideAmounts") private var hideAmounts = false
    @AppStorage("finflow.appearance") private var appearanceRaw = FinFlowAppearance.system.rawValue
    @Environment(FinFlowSession.self) private var session
    @Environment(FinFlowBiometricAuth.self) private var biometric
    @Environment(\.locale) private var locale
    @State private var activeSheet: ProfileSheet?
    @State private var now = Date()

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            FFHeaderlessPage(contentSpacing: 24) {
                profileContent
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .accounts:
                WalletView()
            case .budgets:
                BudgetsView()
            case .goals:
                SavingsGoalsView()
            case .categories:
                CategoryManagementView()
            case .appearance:
                AppearanceSettingsView()
            case .language:
                LanguageSettingsView()
            case .faceID:
                FaceIDSettingsView(session: session, biometric: biometric)
            case .localAccount:
                LocalAccountSheet(session: session, biometric: biometric)
            case .connections:
                FinancialConnectionsView()
            case .export:
                ExportDataView()
            case .privacy:
                PrivacyInfoView()
            }
        }
        .onAppear {
            now = .now
        }
        .task {
            #if DEBUG
            if let raw = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_PROFILE_SHEET"],
               let sheet = ProfileSheet(rawValue: raw) {
                try? await Task.sleep(nanoseconds: 250_000_000)
                activeSheet = sheet
            }
            #endif
        }
    }

    // MARK: Content

    private var profileContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            profileIdentityRow

            profileSection("管理") {
                managementRows
            }

            profileSection("偏好设置") {
                preferenceRows
            }

            profileSection("本机数据") {
                dataRows
            }

            profileSection("关于") {
                aboutRow
            }
        }
    }

    private var profileIdentityRow: some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Text(avatarInitial)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(FinFlowColor.ink)
                .frame(width: 52, height: 52)
                .background(Circle().fill(FinFlowColor.surfaceMuted))

            VStack(alignment: .leading, spacing: 3) {
                Text(displayName)
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                    .lineLimit(1)
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
    }

    // MARK: Sections

    private func profileSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey(title))
                .font(FinFlowFont.caption.weight(.semibold))
                .foregroundStyle(FinFlowColor.textSecondary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                content()
            }
            .background(
                FinFlowColor.surface,
                in: RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
            )
        }
    }

    @ViewBuilder
    private var managementRows: some View {
        settingsButton(
            icon: "wallet.pass",
            title: "钱包",
            identifier: "profile.accounts"
        ) {
            activeSheet = .accounts
        }

        rowDivider

        settingsButton(
            icon: "chart.line.uptrend.xyaxis",
            title: "预算",
            identifier: "profile.budgets"
        ) {
            activeSheet = .budgets
        }

        rowDivider

        settingsButton(
            icon: "target",
            title: "储蓄目标",
            identifier: "profile.goals"
        ) {
            activeSheet = .goals
        }

        rowDivider

        settingsButton(
            icon: "tag",
            title: "分类",
            identifier: "profile.categories"
        ) {
            activeSheet = .categories
        }
    }

    @ViewBuilder
    private var preferenceRows: some View {
        settingsButton(
            icon: "person.crop.circle",
            title: "本机账户",
            subtitle: localAccountSubtitle,
            identifier: "profile.account"
        ) {
            activeSheet = .localAccount
        }

        rowDivider

        settingsButton(
            icon: "globe",
            title: "语言",
            subtitle: languageTitle,
            identifier: "profile.language"
        ) {
            activeSheet = .language
        }

        rowDivider

        settingsButton(
            icon: "circle.lefthalf.filled",
            title: "外观",
            subtitle: appearanceTitle,
            identifier: "profile.appearance"
        ) {
            activeSheet = .appearance
        }

        rowDivider

        if session.hasLocalAccount {
            settingsButton(
                icon: "faceid",
                title: "Face ID",
                subtitle: biometric.isEnabled ? "已开启" : "未开启",
                identifier: "profile.faceID"
            ) {
                activeSheet = .faceID
            }

            rowDivider
        }

        infoRow(label: "报表币种", value: reportCurrency)

        rowDivider

        settingsButton(
            icon: "link",
            title: "金融连接",
            identifier: "profile.connections"
        ) {
            activeSheet = .connections
        }

        rowDivider

        settingsButton(
            icon: "square.and.arrow.up",
            title: "导出数据",
            identifier: "profile.export"
        ) {
            activeSheet = .export
        }

        rowDivider

        settingsButton(
            icon: "hand.raised",
            title: "隐私",
            identifier: "profile.privacy"
        ) {
            activeSheet = .privacy
        }
    }

    @ViewBuilder
    private var dataRows: some View {
        dataRow(label: "账单记录", value: "\(transactions.count + transfers.count) 笔")

        rowDivider

        dataRow(label: "账户", value: "\(accounts.count) 个")

        rowDivider

        dataRow(label: "分类", value: "\(categories.count) 个")

        rowDivider

        dataRow(label: "预算规则", value: "\(budgets.count) 条")

        rowDivider

        dataRow(label: "储蓄目标", value: "\(goals.count) 个")

        rowDivider

        dataRow(label: "最早记录", value: earliestEntryLabel)
    }

    private var aboutRow: some View {
        HStack {
            Text("FinFlow")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
            Spacer()
            Text("黑金版 · 版本 1.0")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(height: 0.5)
            .padding(.leading, 16)
            .accessibilityHidden(true)
    }

    // MARK: Rows

    private func settingsButton(
        icon: String,
        title: String,
        subtitle: String? = nil,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            FinFlowHaptics.selection()
            action()
        } label: {
            HStack(spacing: FinFlowLayout.groupSpacing) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey(title))
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    if let subtitle {
                        Text(LocalizedStringKey(subtitle))
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Text(LocalizedStringKey(label))
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: FinFlowLayout.tightSpacing)
            Text(LocalizedStringKey(value))
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
    }

    private func dataRow(label: String, value: String) -> some View {
        HStack {
            Text(LocalizedStringKey(label))
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.ink)
            Spacer()
            Text(value)
                .font(FinFlowFont.label)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
    }

    // MARK: Derived data

    private var displayName: String {
        let trimmed = profiles.first?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "朋友" : trimmed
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

    private var localAccountSubtitle: String {
        if session.isSignedIn, let email = session.email {
            return email
        }
        return "未登录"
    }

    private var earliestEntryLabel: String {
        let dates = transactions.map(\.date) + transfers.map(\.date)
        guard let earliest = dates.min() else { return "暂无记录" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter.string(from: earliest)
    }
}
