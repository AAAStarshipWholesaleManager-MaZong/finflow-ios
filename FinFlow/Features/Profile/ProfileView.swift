import SwiftData
import SwiftUI

private enum ProfileSheet: String, Identifiable {
    case accounts
    case budgets
    case goals
    case categories
    case appearance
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
    @State private var activeSheet: ProfileSheet?
    @State private var now = Date()
    @State private var headerCollapsed = false

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowColor.groupedBackground.ignoresSafeArea()

                List {
                    Section {
                        profileIdentityRow
                            .background(
                                GeometryReader { proxy in
                                    Color.clear.preference(
                                        key: FFScrollOffsetKey.self,
                                        value: proxy.frame(in: .named("profileList")).minY
                                    )
                                }
                            )
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }

                    Section("管理") {
                        settingsButton(
                            icon: "wallet.pass",
                            title: "钱包",
                            subtitle: accountsSubtitle,
                            identifier: "profile.accounts"
                        ) {
                            activeSheet = .accounts
                        }

                        settingsButton(
                            icon: "chart.line.uptrend.xyaxis",
                            title: "预算",
                            subtitle: budgetsSubtitle,
                            identifier: "profile.budgets"
                        ) {
                            activeSheet = .budgets
                        }

                        settingsButton(
                            icon: "target",
                            title: "储蓄目标",
                            subtitle: goalsSubtitle,
                            identifier: "profile.goals"
                        ) {
                            activeSheet = .goals
                        }

                        settingsButton(
                            icon: "tag",
                            title: "分类",
                            subtitle: "\(categories.count) 个分类 · 可新增、编辑与删除自定义分类",
                            identifier: "profile.categories"
                        ) {
                            activeSheet = .categories
                        }
                    }

                    Section("偏好设置") {
                        infoRow(label: "语言与地区", value: "简体中文 · 中国")
                        infoRow(label: "报表币种", value: "人民币 · \(reportCurrency)")

                        settingsButton(
                            icon: "circle.lefthalf.filled",
                            title: "外观",
                            subtitle: appearanceTitle,
                            identifier: "profile.appearance"
                        ) {
                            activeSheet = .appearance
                        }

                        infoRow(label: "安全", value: "本机数据 · 未启用应用锁")
                        infoRow(label: "云同步", value: "未配置 · 数据仅保存在本机")

                        settingsButton(
                            icon: "link",
                            title: "金融连接",
                            subtitle: "手动账户可用 · 真实银行连接未配置",
                            identifier: "profile.connections"
                        ) {
                            activeSheet = .connections
                        }

                        settingsButton(
                            icon: "square.and.arrow.up",
                            title: "导出数据",
                            subtitle: "导出本机账本 JSON 备份",
                            identifier: "profile.export"
                        ) {
                            activeSheet = .export
                        }

                        settingsButton(
                            icon: "hand.raised",
                            title: "隐私",
                            subtitle: "本地数据、授权与隐私说明",
                            identifier: "profile.privacy"
                        ) {
                            activeSheet = .privacy
                        }

                        infoRow(label: "删除账户", value: "未登录云端账户")
                    }

                    Section {
                        dataRow(label: "账单记录", value: "\(transactions.count + transfers.count) 笔")
                        dataRow(label: "账户", value: "\(accounts.count) 个")
                        dataRow(label: "分类", value: "\(categories.count) 个")
                        dataRow(label: "预算规则", value: "\(budgets.count) 条")
                        dataRow(label: "储蓄目标", value: "\(goals.count) 个")
                        dataRow(label: "最早记录", value: earliestEntryLabel)
                    } header: {
                        Text("本机数据")
                    } footer: {
                        Text("收支、账户、预算、目标与统计全部在这台设备上计算。当前没有云端登录、银行连接或支付平台连接。")
                    }

                    Section("关于") {
                        HStack {
                            Text("FinFlow")
                                .font(FinFlowFont.label)
                                .foregroundStyle(FinFlowColor.ink)
                            Spacer()
                            Text("Black Edition · 版本 1.0")
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textSecondary)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .coordinateSpace(name: "profileList")
                .onPreferenceChange(FFScrollOffsetKey.self) { offset in
                    let shouldCollapse = headerCollapsed ? offset < -14 : offset < -32
                    guard shouldCollapse != headerCollapsed else { return }
                    withAnimation(.easeInOut(duration: 0.22)) {
                        headerCollapsed = shouldCollapse
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    Color.clear
                        .frame(height: FinFlowLayout.contentBottomInset)
                        .accessibilityHidden(true)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                topBar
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

    // MARK: Header

    private var topBar: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: headerCollapsed ? 0 : 2) {
                Text("我的")
                    .font(headerCollapsed ? FinFlowFont.strong : FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                    .accessibilityIdentifier("profile.title")
                if !headerCollapsed {
                    Text("账户、偏好与本机数据")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .transition(.opacity)
                }
            }
            Spacer()
        }
        .padding(.horizontal, FinFlowLayout.pageHorizontal)
        .padding(.top, headerCollapsed ? 2 : FinFlowLayout.microSpacing)
        .padding(.bottom, headerCollapsed ? 4 : FinFlowLayout.tightSpacing)
        .background(FinFlowColor.groupedBackground.ignoresSafeArea(edges: .top))
        .animation(.easeInOut(duration: 0.22), value: headerCollapsed)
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
                Text("本机账本 · 未登录云端")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)
        }
        .padding(.vertical, FinFlowLayout.tightSpacing)
    }

    // MARK: Rows

    private func settingsButton(
        icon: String,
        title: String,
        subtitle: String,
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
                    Text(title)
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    Text(subtitle)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Text(label)
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: FinFlowLayout.tightSpacing)
            Text(value)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func dataRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.ink)
            Spacer()
            Text(value)
                .font(FinFlowFont.label)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.textSecondary)
        }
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

    private var accountsSubtitle: String {
        guard !accounts.isEmpty else { return "还没有账户 · 添加银行卡、钱包或现金" }
        let total = FinanceCalculator.totalBalance(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        let amount = FinFlowFormat.money(total, masked: hideAmounts)
        return "\(accounts.count) 个账户 · 总资产 \(amount)"
    }

    private var budgetsSubtitle: String {
        let active = FinanceCalculator.activeBudgets(
            budgets,
            forMonthContaining: now,
            calendar: calendar
        )
        guard let overall = active.first(where: { $0.category == nil }) else {
            return active.isEmpty ? "还没有预算 · 设置总预算与分类上限" : "已设置 \(active.count) 条分类预算 · 可补充总预算"
        }
        let bounds = FinanceCalculator.monthBounds(containing: now, calendar: calendar)
        let spent = FinanceCalculator.expenseTotal(
            transactions: transactions,
            start: bounds.start,
            end: bounds.end
        )
        let snapshot = FinanceCalculator.budgetSnapshot(limit: overall.amount, spent: spent)
        let percent = FinFlowFormat.percent(max(snapshot.ratio, 0), fractionDigits: 0)
        return "本月总预算已用 \(percent) · \(snapshot.status.title)"
    }

    private var goalsSubtitle: String {
        guard !goals.isEmpty else { return "还没有目标 · 设定金额与日期，逐步积累" }
        let summary = FinanceCalculator.savingsGoalSummary(goals)
        if summary.completedCount == summary.count {
            return "\(summary.count) 个目标 · 已全部达成"
        }
        let saved = FinFlowFormat.money(summary.totalSaved, masked: hideAmounts)
        let target = FinFlowFormat.money(summary.totalTarget, masked: hideAmounts)
        return "\(summary.count) 个目标 · 已存 \(saved) / \(target)"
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
