import SwiftData
import SwiftUI

private enum ProfileSheet: String, Identifiable {
    case accounts
    case budgets
    case categories

    var id: String { rawValue }
}

/// "我的" hub: personal summary, entry points to accounts / budgets / category
/// management, and an elastic local-data drawer. All data stays on device.
struct ProfileView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    @AppStorage("finflow.hideAmounts") private var hideAmounts = false
    @State private var activeSheet: ProfileSheet?
    @State private var drawerExpanded = false
    @State private var now = Date()

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowBackground()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                            profileHeader
                                .ffStaggeredAppear(0)

                            hub
                                .ffStaggeredAppear(1)

                            dataDrawer
                                .id("profile.dataSection")
                                .ffStaggeredAppear(2)

                            aboutSection
                                .ffStaggeredAppear(3)
                        }
                        .padding(.horizontal, FinFlowLayout.pageHorizontal)
                        .padding(.top, FinFlowLayout.tightSpacing)
                        .padding(.bottom, FinFlowLayout.moduleSpacing)
                    }
                    .scrollIndicators(.hidden)
                    .ffBottomNavigationClearance()
                    .task {
                        #if DEBUG
                        if ProcessInfo.processInfo.environment["FINFLOW_DEBUG_PROFILE_DRAWER"] == "1" {
                            drawerExpanded = true
                            try? await Task.sleep(nanoseconds: 400_000_000)
                            withAnimation(reduceMotion ? nil : FinFlowMotion.drawer) {
                                proxy.scrollTo("profile.dataSection", anchor: .top)
                            }
                        }
                        #endif
                    }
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
                AccountsView()
            case .budgets:
                BudgetsView()
            case .categories:
                CategoryManagementView()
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

    // MARK: Top bar

    private var topBar: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                Text("我的")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                    .accessibilityIdentifier("profile.title")
                Text("账户、预算与本机数据")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }
            Spacer()
        }
        .padding(.horizontal, FinFlowLayout.pageHorizontal)
        .padding(.top, FinFlowLayout.microSpacing)
        .padding(.bottom, FinFlowLayout.tightSpacing)
        .background(FinFlowColor.background.ignoresSafeArea(edges: .top))
    }

    // MARK: Profile header

    private var profileHeader: some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [FinFlowColor.brand, FinFlowColor.brand.opacity(0.62)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text(avatarInitial)
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white)
            }
            .frame(width: 54, height: 54)

            VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                Text(displayName)
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                    .lineLimit(1)
                Text("本机账本 · 数据只保存在这台设备")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)
        }
        .padding(.vertical, FinFlowLayout.tightSpacing)
    }

    // MARK: Hub

    private var hub: some View {
        VStack(spacing: 0) {
            hubRow(
                icon: "wallet.pass.fill",
                tint: FinFlowColor.brandInk,
                title: "账户管理",
                subtitle: accountsSubtitle,
                identifier: "profile.accounts"
            ) {
                activeSheet = .accounts
            }

            FinFlowDivider()

            hubRow(
                icon: "gauge.with.dots.needle.33percent",
                tint: FinFlowColor.warning,
                title: "预算管理",
                subtitle: budgetsSubtitle,
                identifier: "profile.budgets"
            ) {
                activeSheet = .budgets
            }

            FinFlowDivider()

            hubRow(
                icon: "tag.fill",
                tint: FinFlowColor.transfer,
                title: "分类管理",
                subtitle: "\(categories.count) 个分类 · 可新增、编辑与删除自定义分类",
                identifier: "profile.categories"
            ) {
                activeSheet = .categories
            }
        }
        .padding(.horizontal, FinFlowLayout.groupSpacing)
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
                .strokeBorder(FinFlowColor.hairline.opacity(0.8), lineWidth: 0.8)
        )
    }

    private func hubRow(
        icon: String,
        tint: Color,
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
                ZStack {
                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        .fill(tint.opacity(0.12))
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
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
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
            .padding(.vertical, FinFlowLayout.groupSpacing)
            .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.99, pressedOpacity: 0.78))
        .accessibilityIdentifier(identifier)
    }

    // MARK: Local data drawer

    private var dataDrawer: some View {
        let totalEntries = transactions.count + transfers.count

        return VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            Text("本机数据")
                .font(FinFlowFont.title)
                .foregroundStyle(FinFlowColor.ink)

            FFElasticDrawer(
                isExpanded: $drawerExpanded,
                collapsedHeight: 150,
                expandedHeight: 384
            ) {
                VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                    Capsule(style: .continuous)
                        .fill(FinFlowColor.hairline)
                        .frame(width: 34, height: 4)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 2)

                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("这台设备上的账本")
                                .font(FinFlowFont.label)
                                .foregroundStyle(FinFlowColor.ink)
                            Text(drawerExpanded ? "点按或向下拖动收起" : "点按或向上拖动展开")
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textSecondary)
                        }
                        Spacer(minLength: FinFlowLayout.tightSpacing)
                        Image(systemName: drawerExpanded ? "chevron.down" : "chevron.up")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(FinFlowColor.textTertiary)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(FinFlowColor.surfaceMuted))
                    }

                    drawerRow(label: "账单记录", value: "\(totalEntries) 笔")
                    FinFlowDivider()
                    drawerRow(label: "账户", value: "\(accounts.count) 个")
                    FinFlowDivider()
                    drawerRow(label: "分类", value: "\(categories.count) 个")
                    FinFlowDivider()
                    drawerRow(label: "预算规则", value: "\(budgets.count) 条")
                    FinFlowDivider()
                    drawerRow(label: "最早记录", value: earliestEntryLabel)

                    Spacer(minLength: 0)
                }
                .padding(FinFlowLayout.pageHorizontal)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .background(
                FinFlowColor.surface,
                in: RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
                    .strokeBorder(FinFlowColor.hairline.opacity(0.8), lineWidth: 0.8)
            )
            .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous))
            .onTapGesture {
                FinFlowHaptics.light()
                withAnimation(reduceMotion ? nil : FinFlowMotion.drawer) {
                    drawerExpanded.toggle()
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("profile.dataDrawer")
        }
    }

    private func drawerRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            Spacer()
            Text(value)
                .font(FinFlowFont.label)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.ink)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: About

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(spacing: FinFlowLayout.groupSpacing) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(FinFlowColor.brandInk)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(FinFlowColor.brand.opacity(0.10)))

                VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                    Text("隐私优先")
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    Text("收支、账户、预算与统计全部在本机计算，不上传云端，也不读取银行或支付平台数据。")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            FinFlowDivider()

            HStack {
                Text("FinFlow")
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                Spacer()
                Text("原生 iOS · Liquid Glass")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
        }
        .padding(FinFlowLayout.pageHorizontal)
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
                .strokeBorder(FinFlowColor.hairline.opacity(0.8), lineWidth: 0.8)
        )
    }

    // MARK: Derived data

    private var displayName: String {
        let trimmed = profiles.first?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "朋友" : trimmed
    }

    private var avatarInitial: String {
        String(displayName.prefix(1))
    }

    private var accountsSubtitle: String {
        guard !accounts.isEmpty else { return "还没有账户 · 添加后可计算总资产与各账户余额" }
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

    private var earliestEntryLabel: String {
        let dates = transactions.map(\.date) + transfers.map(\.date)
        guard let earliest = dates.min() else { return "暂无记录" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter.string(from: earliest)
    }
}
