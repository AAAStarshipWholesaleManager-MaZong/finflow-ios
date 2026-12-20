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
        balances(accounts: accounts, transactions: transactions, transfers: transfers)
            .values
            .reduce(Decimal.zero, +)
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
