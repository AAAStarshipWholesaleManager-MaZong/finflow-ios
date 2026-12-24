import Foundation

struct PeriodSummary: Equatable {
    var income: Decimal = .zero
    var expense: Decimal = .zero
    var transactionCount: Int = 0

    var net: Decimal { income - expense }

    var savingsRate: Double {
        guard income > 0 else { return 0 }
        return NSDecimalNumber(decimal: net / income).doubleValue
    }
}

enum TrendRange: String, CaseIterable, Identifiable {
    case sevenDays
    case thirtyDays
    case month

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sevenDays: "7天"
        case .thirtyDays: "30天"
        case .month: "本月"
        }
    }

    var subtitle: String {
        switch self {
        case .sevenDays: "近 7 天支出"
        case .thirtyDays: "近 30 天支出"
        case .month: "本月支出"
        }
    }

    var axisStride: Int {
        switch self {
        case .sevenDays: 1
        case .thirtyDays: 5
        case .month: 3
        }
    }
}

struct TrendPoint: Identifiable, Equatable {
    let date: Date
    let amount: Decimal

    var id: Date { date }

    /// Charts need a `Double`; the money was aggregated as `Decimal` first.
    var plottableAmount: Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }
}

struct TrendData: Equatable {
    let range: TrendRange
    let points: [TrendPoint]
    let startDate: Date
    let endDate: Date
    let total: Decimal

    var isEmpty: Bool {
        points.allSatisfy { $0.amount == .zero }
    }
}

enum BudgetStatus: String, Equatable {
    case onTrack
    case nearLimit
    case exceeded

    var title: String {
        switch self {
        case .onTrack: "正常"
        case .nearLimit: "接近上限"
        case .exceeded: "已超支"
        }
    }

    var symbolName: String {
        switch self {
        case .onTrack: "checkmark.circle.fill"
        case .nearLimit: "exclamationmark.circle.fill"
        case .exceeded: "xmark.octagon.fill"
        }
    }
}

struct BudgetSnapshot: Equatable {
    let limit: Decimal
    let spent: Decimal
    /// Unclamped spending / limit ratio (can exceed 1).
    let ratio: Double
    let remaining: Decimal
    let status: BudgetStatus

    var progress: Double {
        min(max(ratio, 0), 1)
    }
}

struct CategorySpending: Identifiable, Equatable {
    let categoryID: UUID?
    let name: String
    let icon: String
    let colorHex: String
    let amount: Decimal
    let share: Double

    var id: String {
        categoryID?.uuidString ?? "uncategorized"
    }
}

struct MonthTotals: Identifiable, Equatable {
    let monthStart: Date
    let income: Decimal
    let expense: Decimal

    var id: Date { monthStart }
    var net: Decimal { income - expense }
    var savingsRate: Double {
        guard income > 0 else { return 0 }
        return NSDecimalNumber(decimal: net / income).doubleValue
    }
}

struct BudgetHistoryPoint: Identifiable, Equatable {
    let monthStart: Date
    let spent: Decimal
    let budget: Decimal?

    var id: Date { monthStart }
}

struct BalanceOverview: Equatable {
    /// Net balance (assets minus liabilities). Credit-card debt always reduces
    /// this figure and is never treated as a positive asset.
    let total: Decimal
    let assets: Decimal
    /// Positive magnitude of negative balances.
    let liabilities: Decimal
}

struct CreditCardSnapshot: Equatable {
    let limit: Decimal?
    let used: Decimal
    let available: Decimal?
    let due: Decimal

    var utilization: Double? {
        guard let limit, limit > 0 else { return nil }
        return NSDecimalNumber(decimal: used / limit).doubleValue
    }
}

struct AccountBalancePoint: Identifiable, Equatable {
    let date: Date
    let balance: Decimal

    var id: Date { date }
}

struct SavingsGoalSnapshot: Equatable {
    let target: Decimal
    let saved: Decimal
    /// Unclamped saved / target ratio.
    let ratio: Double
    let remaining: Decimal
    let isCompleted: Bool
    /// `nil` when no target date was chosen. Zero means the target date has passed.
    let monthsRemaining: Int?
    let monthlyNeeded: Decimal?

    var progress: Double {
        min(max(ratio, 0), 1)
    }
}

struct SavingsGoalSummary: Equatable {
    let count: Int
    let completedCount: Int
    let totalTarget: Decimal
    let totalSaved: Decimal

    var ratio: Double {
        guard totalTarget > 0 else { return totalSaved > 0 ? 1 : 0 }
        return NSDecimalNumber(decimal: totalSaved / totalTarget).doubleValue
    }

    var progress: Double {
        min(max(ratio, 0), 1)
    }

    var remaining: Decimal {
        max(totalTarget - totalSaved, 0)
    }
}

/// Identifies a budget scope: `nil` category is the overall monthly budget.
struct BudgetScope: Hashable {
    let categoryID: UUID?
}

enum FinanceCalculator {
    // MARK: Date boundaries

    static func monthBounds(
        containing date: Date,
        calendar: Calendar = .current
    ) -> (start: Date, end: Date) {
        let start = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
        let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start
        return (start, end)
    }

    static func previousMonthBounds(
        relativeTo date: Date,
        calendar: Calendar = .current
    ) -> (start: Date, end: Date) {
        let current = monthBounds(containing: date, calendar: calendar)
        let start = calendar.date(byAdding: .month, value: -1, to: current.start) ?? current.start
        return (start, current.start)
    }

    // MARK: Balances

    static func balances(
        accounts: [Account],
        transactions: [Transaction],
        transfers: [Transfer]
    ) -> [UUID: Decimal] {
        var result = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0.initialBalance) })

        for transaction in transactions {
            guard let accountID = transaction.account?.id else { continue }
            switch transaction.kind {
            case .income:
                result[accountID, default: .zero] += transaction.amount
            case .expense:
                result[accountID, default: .zero] -= transaction.amount
            case .transfer:
                break
            }
        }

        for transfer in transfers {
            guard let fromID = transfer.fromAccount?.id,
                  let toID = transfer.toAccount?.id else { continue }
            guard fromID != toID else { continue }
            result[fromID, default: .zero] -= transfer.amount
            result[toID, default: .zero] += transfer.amount
        }

        return result
    }

    static func totalBalance(
        accounts: [Account],
        transactions: [Transaction],
        transfers: [Transfer]
    ) -> Decimal {
        balanceOverview(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        ).total
    }

    static func balanceOverview(
        accounts: [Account],
        transactions: [Transaction],
        transfers: [Transfer]
    ) -> BalanceOverview {
        let balances = balances(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        var assets: Decimal = .zero
        var liabilities: Decimal = .zero
        for account in accounts {
            let value = balances[account.id] ?? account.initialBalance
            if value > 0 {
                assets += value
            } else if value < 0 {
                liabilities += -value
            }
        }
        return BalanceOverview(
            total: assets - liabilities,
            assets: assets,
            liabilities: liabilities
        )
    }

    static func accountSummary(
        transactions: [Transaction],
        accountID: UUID
    ) -> PeriodSummary {
        var summary = PeriodSummary()
        for transaction in transactions where transaction.account?.id == accountID {
            switch transaction.kind {
            case .income:
                summary.income += transaction.amount
                summary.transactionCount += 1
            case .expense:
                summary.expense += transaction.amount
                summary.transactionCount += 1
            case .transfer:
                break
            }
        }
        return summary
    }

    static func creditCardSnapshot(balance: Decimal, limit: Decimal?) -> CreditCardSnapshot {
        let used = max(-balance, 0)
        let available = limit.map { max($0 - used, 0) }
        return CreditCardSnapshot(
            limit: limit,
            used: used,
            available: available,
            due: used
        )
    }

    static func accountBalanceTrend(
        account: Account,
        transactions: [Transaction],
        transfers: [Transfer],
        days: Int = 30,
        endingAt date: Date,
        calendar: Calendar = .current
    ) -> [AccountBalancePoint] {
        guard days > 0 else { return [] }
        let today = calendar.startOfDay(for: date)
        guard let start = calendar.date(byAdding: .day, value: -(days - 1), to: today) else {
            return []
        }
        let accountID = account.id
        var balance = account.initialBalance

        for transaction in transactions where transaction.account?.id == accountID {
            guard transaction.date < start else { continue }
            apply(transaction: transaction, to: &balance)
        }
        for transfer in transfers {
            guard transfer.date < start else { continue }
            apply(transfer: transfer, accountID: accountID, to: &balance)
        }

        var points: [AccountBalancePoint] = []
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start),
                  let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else {
                continue
            }
            for transaction in transactions
            where transaction.account?.id == accountID
                && transaction.date >= day
                && transaction.date < nextDay {
                apply(transaction: transaction, to: &balance)
            }
            for transfer in transfers
            where transfer.date >= day && transfer.date < nextDay {
                apply(transfer: transfer, accountID: accountID, to: &balance)
            }
            points.append(AccountBalancePoint(date: day, balance: balance))
        }
        return points
    }

    private static func apply(transaction: Transaction, to balance: inout Decimal) {
        switch transaction.kind {
        case .income:
            balance += transaction.amount
        case .expense:
            balance -= transaction.amount
        case .transfer:
            break
        }
    }

    private static func apply(
        transfer: Transfer,
        accountID: UUID,
        to balance: inout Decimal
    ) {
        let fromID = transfer.fromAccount?.id
        let toID = transfer.toAccount?.id
        guard fromID != toID else { return }
        if fromID == accountID {
            balance -= transfer.amount
        }
        if toID == accountID {
            balance += transfer.amount
        }
    }

    // MARK: Period summaries

    static func summary(
        transactions: [Transaction],
        start: Date,
        end: Date
    ) -> PeriodSummary {
        var summary = PeriodSummary()

        for transaction in transactions {
            guard transaction.date >= start, transaction.date < end else { continue }
            switch transaction.kind {
            case .income:
                summary.income += transaction.amount
                summary.transactionCount += 1
            case .expense:
                summary.expense += transaction.amount
                summary.transactionCount += 1
            case .transfer:
                break
            }
        }

        return summary
    }

    static func summary(
        transactions: [Transaction],
        in interval: DateInterval
    ) -> PeriodSummary {
        summary(transactions: transactions, start: interval.start, end: interval.end)
    }

    static func monthSummary(
        transactions: [Transaction],
        containing date: Date,
        calendar: Calendar = .current
    ) -> PeriodSummary {
        let bounds = monthBounds(containing: date, calendar: calendar)
        return summary(transactions: transactions, start: bounds.start, end: bounds.end)
    }

    static func previousMonthSummary(
        transactions: [Transaction],
        relativeTo date: Date,
        calendar: Calendar = .current
    ) -> PeriodSummary {
        let bounds = previousMonthBounds(relativeTo: date, calendar: calendar)
        return summary(transactions: transactions, start: bounds.start, end: bounds.end)
    }

    // MARK: Feeds

    static func recentEntries(
        transactions: [Transaction],
        transfers: [Transfer],
        limit: Int = 6
    ) -> [LedgerEntry] {
        let entries = transactions.map(LedgerEntry.transaction)
            + transfers.map(LedgerEntry.transfer)

        let sorted = entries.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date > rhs.date }
            return lhs.createdAt > rhs.createdAt
        }

        return Array(sorted.prefix(max(0, limit)))
    }

    // MARK: Category breakdown

    static func categoryBreakdown(
        transactions: [Transaction],
        start: Date,
        end: Date,
        kind: TransactionKind
    ) -> [CategorySpending] {
        var totals: [UUID?: (name: String, icon: String, colorHex: String, amount: Decimal)] = [:]
        var total: Decimal = .zero

        for transaction in transactions where transaction.kind == kind {
            guard transaction.date >= start, transaction.date < end else { continue }
            if let category = transaction.category {
                let current = totals[category.id]
                totals[category.id] = (
                    name: category.name,
                    icon: category.icon,
                    colorHex: category.colorHex,
                    amount: (current?.amount ?? .zero) + transaction.amount
                )
            } else {
                let current = totals[nil]
                totals[nil] = (
                    name: "未分类",
                    icon: "questionmark.circle.fill",
                    colorHex: "#94A3B8",
                    amount: (current?.amount ?? .zero) + transaction.amount
                )
            }
            total += transaction.amount
        }

        return totals
            .map { key, value in
                CategorySpending(
                    categoryID: key,
                    name: value.name,
                    icon: value.icon,
                    colorHex: value.colorHex,
                    amount: value.amount,
                    share: total > 0
                        ? NSDecimalNumber(decimal: value.amount / total).doubleValue
                        : 0
                )
            }
            .sorted { lhs, rhs in
                if lhs.amount != rhs.amount { return lhs.amount > rhs.amount }
                return lhs.name < rhs.name
            }
    }

    // MARK: Monthly totals

    static func monthlyTotals(
        transactions: [Transaction],
        months: Int,
        endingAt date: Date,
        calendar: Calendar = .current
    ) -> [MonthTotals] {
        guard months > 0 else { return [] }
        let currentStart = monthBounds(containing: date, calendar: calendar).start

        return stride(from: -(months - 1), through: 0, by: 1).compactMap { offset in
            guard let monthStart = calendar.date(byAdding: .month, value: offset, to: currentStart),
                  let monthEnd = calendar.date(byAdding: .month, value: 1, to: monthStart) else {
                return nil
            }
            let summary = summary(transactions: transactions, start: monthStart, end: monthEnd)
            return MonthTotals(
                monthStart: monthStart,
                income: summary.income,
                expense: summary.expense
            )
        }
    }

    // MARK: Budgets

    static func budgetSnapshot(limit: Decimal, spent: Decimal) -> BudgetSnapshot {
        let ratio: Double
        if limit > 0 {
            ratio = NSDecimalNumber(decimal: spent / limit).doubleValue
        } else {
            ratio = spent > 0 ? Double.greatestFiniteMagnitude : 0
        }

        let status: BudgetStatus
        if spent > limit {
            status = .exceeded
        } else if ratio >= 0.8 {
            status = .nearLimit
        } else {
            status = .onTrack
        }

        return BudgetSnapshot(
            limit: limit,
            spent: spent,
            ratio: ratio,
            remaining: limit - spent,
            status: status
        )
    }

    static func expenseTotal(
        transactions: [Transaction],
        start: Date,
        end: Date
    ) -> Decimal {
        summary(transactions: transactions, start: start, end: end).expense
    }

    static func categoryExpense(
        transactions: [Transaction],
        categoryID: UUID?,
        start: Date,
        end: Date
    ) -> Decimal {
        guard let categoryID else {
            return transactions.reduce(Decimal.zero) { partial, transaction in
                guard transaction.kind == .expense,
                      transaction.category == nil,
                      transaction.date >= start,
                      transaction.date < end else { return partial }
                return partial + transaction.amount
            }
        }

        return transactions.reduce(Decimal.zero) { partial, transaction in
            guard transaction.kind == .expense,
                  transaction.category?.id == categoryID,
                  transaction.date >= start,
                  transaction.date < end else { return partial }
            return partial + transaction.amount
        }
    }

    /// Latest budget per scope that has started by the end of the given month.
    /// The overall budget (nil category) is listed first.
    static func activeBudgets(
        _ budgets: [Budget],
        forMonthContaining date: Date,
        calendar: Calendar = .current
    ) -> [Budget] {
        let monthEnd = monthBounds(containing: date, calendar: calendar).end
        var latest: [BudgetScope: Budget] = [:]

        for budget in budgets where budget.startMonth < monthEnd {
            let key = BudgetScope(categoryID: budget.category?.id)
            if let existing = latest[key] {
                if budget.startMonth > existing.startMonth {
                    latest[key] = budget
                } else if budget.startMonth == existing.startMonth,
                          budget.createdAt > existing.createdAt {
                    latest[key] = budget
                }
            } else {
                latest[key] = budget
            }
        }

        return latest.values.sorted { lhs, rhs in
            switch (lhs.category, rhs.category) {
            case (nil, nil): return lhs.createdAt < rhs.createdAt
            case (nil, _): return true
            case (_, nil): return false
            case (let left?, let right?):
                if left.sortOrder != right.sortOrder { return left.sortOrder < right.sortOrder }
                return left.name < right.name
            }
        }
    }

    static func monthlyBudgetHistory(
        budgets: [Budget],
        transactions: [Transaction],
        months: Int,
        endingAt date: Date,
        calendar: Calendar = .current
    ) -> [BudgetHistoryPoint] {
        monthlyTotals(
            transactions: transactions,
            months: months,
            endingAt: date,
            calendar: calendar
        ).map { totals in
            let overall = activeBudgets(
                budgets,
                forMonthContaining: totals.monthStart,
                calendar: calendar
            ).first { $0.category == nil }
            return BudgetHistoryPoint(
                monthStart: totals.monthStart,
                spent: totals.expense,
                budget: overall?.amount
            )
        }
    }

    // MARK: Savings goals

    static func savingsGoalSnapshot(
        target: Decimal,
        saved: Decimal,
        targetDate: Date?,
        now: Date,
        calendar: Calendar = .current
    ) -> SavingsGoalSnapshot {
        let isCompleted = target > 0 && saved >= target
        let ratio: Double
        if target > 0 {
            ratio = NSDecimalNumber(decimal: saved / target).doubleValue
        } else {
            ratio = 0
        }
        let remaining = max(target - saved, 0)

        var monthsRemaining: Int?
        if let targetDate {
            let today = calendar.startOfDay(for: now)
            let targetDay = calendar.startOfDay(for: targetDate)
            if targetDay < today {
                monthsRemaining = 0
            } else {
                let nowMonth = monthBounds(containing: now, calendar: calendar).start
                let targetMonth = monthBounds(containing: targetDate, calendar: calendar).start
                let diff = calendar.dateComponents([.month], from: nowMonth, to: targetMonth).month ?? 0
                monthsRemaining = max(diff, 1)
            }
        }

        var monthlyNeeded: Decimal?
        if !isCompleted, target > 0, let monthsRemaining {
            if monthsRemaining == 0 {
                monthlyNeeded = remaining
            } else {
                monthlyNeeded = remaining / Decimal(monthsRemaining)
            }
        }

        return SavingsGoalSnapshot(
            target: target,
            saved: saved,
            ratio: ratio,
            remaining: remaining,
            isCompleted: isCompleted,
            monthsRemaining: monthsRemaining,
            monthlyNeeded: monthlyNeeded
        )
    }

    static func savingsGoalSummary(_ goals: [SavingsGoal]) -> SavingsGoalSummary {
        var totalTarget: Decimal = .zero
        var totalSaved: Decimal = .zero
        var completedCount = 0

        for goal in goals {
            totalTarget += goal.targetAmount
            totalSaved += goal.savedAmount
            if goal.targetAmount > 0, goal.savedAmount >= goal.targetAmount {
                completedCount += 1
            }
        }

        return SavingsGoalSummary(
            count: goals.count,
            completedCount: completedCount,
            totalTarget: totalTarget,
            totalSaved: totalSaved
        )
    }

    // MARK: Spending trend

    static func spendingTrend(
        transactions: [Transaction],
        range: TrendRange,
        now: Date,
        calendar: Calendar = .current
    ) -> TrendData {
        let today = calendar.startOfDay(for: now)
        let dayStarts: [Date]

        switch range {
        case .sevenDays:
            dayStarts = (-6...0).compactMap {
                calendar.date(byAdding: .day, value: $0, to: today)
            }
        case .thirtyDays:
            dayStarts = (-29...0).compactMap {
                calendar.date(byAdding: .day, value: $0, to: today)
            }
        case .month:
            let start = monthBounds(containing: now, calendar: calendar).start
            var days: [Date] = []
            var cursor = start
            while cursor <= today {
                days.append(cursor)
                guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = next
            }
            dayStarts = days.isEmpty ? [today] : days
        }

        var totalsByDay: [Date: Decimal] = [:]
        for transaction in transactions where transaction.kind == .expense {
            let day = calendar.startOfDay(for: transaction.date)
            totalsByDay[day, default: .zero] += transaction.amount
        }

        let points = dayStarts.map { day in
            TrendPoint(date: day, amount: totalsByDay[day] ?? .zero)
        }

        let startDate = dayStarts.first ?? today
        let endDate = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let total = points.reduce(Decimal.zero) { $0 + $1.amount }

        return TrendData(
            range: range,
            points: points,
            startDate: startDate,
            endDate: endDate,
            total: total
        )
    }
}
