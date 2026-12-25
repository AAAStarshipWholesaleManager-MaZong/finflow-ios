import Foundation

enum PulseTone: Equatable {
    case positive
    case neutral
    case caution
}

enum PulseKind: String, Hashable {
    case spending
    case savings
    case topCategory
}

struct PulseItem: Identifiable, Equatable {
    let kind: PulseKind
    let symbol: String
    let title: String
    let detail: String
    let tone: PulseTone

    var id: PulseKind { kind }
}

struct AccountBalance: Identifiable {
    let id: UUID
    let name: String
    let type: AccountType
    let icon: String
    let colorHex: String
    let balance: Decimal
}

enum HomeAssetMode: Equatable {
    /// The ledger has at least one account, so the hero shows total assets.
    case personalAssets
    /// No personal accounts are configured; Home degrades to an everyday
    /// spending overview. Transactions still have an optional account, so
    /// bookkeeping remains usable without assets.
    case everydaySpending
}

struct HomeSnapshot {
    let totalBalance: Decimal
    let accountCount: Int
    let monthIncome: Decimal
    let monthExpense: Decimal
    let monthNet: Decimal
    let savingsRate: Double
    let previousMonthNet: Decimal
    let previousMonthExpense: Decimal
    let assetChange: Decimal
    let assetMode: HomeAssetMode
    let monthTitle: String
    let recentEntries: [LedgerEntry]
    let pulseItems: [PulseItem]
}

/// Presentation model for the Home dashboard. All values are derived from the same
/// SwiftData fetch passed in by `HomeView`; this type holds no duplicate storage.
struct HomeViewModel {
    let accounts: [Account]
    let transactions: [Transaction]
    let transfers: [Transfer]
    let profile: UserProfile?
    let calendar: Calendar

    init(
        accounts: [Account],
        transactions: [Transaction],
        transfers: [Transfer],
        profile: UserProfile?,
        calendar: Calendar = .current
    ) {
        self.accounts = accounts
        self.transactions = transactions
        self.transfers = transfers
        self.profile = profile
        self.calendar = calendar
    }

    var currencyCode: String {
        profile?.currencyCode ?? "CNY"
    }

    var displayName: String {
        let trimmed = profile?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "朋友" : trimmed
    }

    var avatarInitial: String {
        String(displayName.prefix(1))
    }

    /// Personal assets are considered configured when the ledger has an account.
    /// No schema change is required: `Transaction.account` is already optional,
    /// so expenses and income can still be recorded in everyday-spending mode.
    var assetMode: HomeAssetMode {
        accounts.isEmpty ? .everydaySpending : .personalAssets
    }

    func snapshot(now: Date, masked: Bool) -> HomeSnapshot {
        let total = FinanceCalculator.totalBalance(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        let current = FinanceCalculator.monthSummary(
            transactions: transactions,
            containing: now,
            calendar: calendar
        )
        let previous = FinanceCalculator.previousMonthSummary(
            transactions: transactions,
            relativeTo: now,
            calendar: calendar
        )

        return HomeSnapshot(
            totalBalance: total,
            accountCount: accounts.count,
            monthIncome: current.income,
            monthExpense: current.expense,
            monthNet: current.net,
            savingsRate: current.savingsRate,
            previousMonthNet: previous.net,
            previousMonthExpense: previous.expense,
            // Change in assets since the end of last month is this month's net movement.
            assetChange: current.net,
            assetMode: assetMode,
            monthTitle: FinFlowFormat.monthTitle(now, calendar: calendar),
            recentEntries: FinanceCalculator.recentEntries(
                transactions: transactions,
                transfers: transfers,
                limit: 6
            ),
            pulseItems: makePulseItems(
                now: now,
                current: current,
                previous: previous,
                masked: masked
            )
        )
    }

    func trend(for range: TrendRange, now: Date) -> TrendData {
        FinanceCalculator.spendingTrend(
            transactions: transactions,
            range: range,
            now: now,
            calendar: calendar
        )
    }

    func accountBalances() -> [AccountBalance] {
        let balances = FinanceCalculator.balances(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        return accounts.map { account in
            AccountBalance(
                id: account.id,
                name: account.name,
                type: account.type,
                icon: account.icon,
                colorHex: account.colorHex,
                balance: balances[account.id] ?? account.initialBalance
            )
        }
    }

    // MARK: Derived finance pulse

    private func makePulseItems(
        now: Date,
        current: PeriodSummary,
        previous: PeriodSummary,
        masked: Bool
    ) -> [PulseItem] {
        var items: [PulseItem] = []

        func formatted(_ value: Decimal) -> String {
            FinFlowFormat.money(value, currencyCode: currencyCode, masked: masked)
        }

        // 1. Spending direction vs. last month — only when both months have data.
        if current.expense > 0, previous.expense > 0 {
            let change = (current.expense - previous.expense) / previous.expense
            let changePercent = NSDecimalNumber(decimal: change).doubleValue * 100
            let isDown = changePercent <= 0
            items.append(
                PulseItem(
                    kind: .spending,
                    symbol: isDown ? "arrow.down.right.circle.fill" : "arrow.up.right.circle.fill",
                    title: isDown ? L10n.string("支出较上月下降") : L10n.string("支出较上月上升"),
                    detail: L10n.format("本月支出 %@，较上月%@ %@。", formatted(current.expense), isDown ? L10n.string("减少") : L10n.string("增加"), FinFlowFormat.percent(abs(changePercent) / 100)),
                    tone: isDown ? .positive : .caution
                )
            )
        }

        // 2. Savings rate.
        if current.income > 0 {
            let rate = masked ? "•••" : FinFlowFormat.percent(current.savingsRate)
            let detail = masked
                ? L10n.string("收入与净结余金额已隐藏。")
                : L10n.format("本月收入 %@，净结余 %@。", formatted(current.income), formatted(current.net))
            items.append(
                PulseItem(
                    kind: .savings,
                    symbol: current.savingsRate >= 0.2 ? "leaf.fill" : "chart.bar.fill",
                    title: L10n.format("储蓄率 %@", rate),
                    detail: detail,
                    tone: current.net >= 0 ? .positive : .caution
                )
            )
        } else {
            items.append(
                PulseItem(
                    kind: .savings,
                    symbol: "chart.bar.fill",
                    title: "本月还没有收入记录",
                    detail: L10n.string("记录收入后，这里会按真实数据计算储蓄率。"),
                    tone: .neutral
                )
            )
        }

        // 3. Largest expense category this month.
        let bounds = FinanceCalculator.monthBounds(containing: now, calendar: calendar)
        var totalsByCategory: [String: Decimal] = [:]
        for transaction in transactions where transaction.kind == .expense {
            guard transaction.date >= bounds.start, transaction.date < bounds.end else { continue }
            let name = transaction.category?.name ?? "未分类"
            totalsByCategory[name, default: .zero] += transaction.amount
        }
        if let top = totalsByCategory.max(by: { $0.value < $1.value }),
           top.value > 0,
           current.expense > 0 {
            let share = top.value / current.expense
            let shareText = masked
                ? "•••"
                : FinFlowFormat.percent(NSDecimalNumber(decimal: share).doubleValue)
            items.append(
                PulseItem(
                    kind: .topCategory,
                    symbol: "chart.pie.fill",
                    title: L10n.format("%@是本月最大支出类别", top.key),
                    detail: L10n.format("共 %@，占本月支出的 %@。", formatted(top.value), shareText),
                    tone: .neutral
                )
            )
        }

        return items
    }
}
