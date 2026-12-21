import SwiftData
import XCTest
@testable import FinFlow

@MainActor
final class FinanceCalculatorTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? TimeZone.current
        return calendar
    }

    private func makeContainer() throws -> ModelContainer {
        let schema = Schema([
            Account.self,
            FinFlow.Category.self,
            Transaction.self,
            Transfer.self,
            UserProfile.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    private func makeDate(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 12,
        _ minute: Int = 0,
        calendar: Calendar
    ) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components) ?? .distantPast
    }

    // MARK: Seed integrity

    func testSeedDataProducesExpectedTotalsAndIsIdempotent() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let calendar = utcCalendar
        let now = makeDate(2026, 12, 15, 20, calendar: calendar)
        let fixedDump = try context.fetchCount(FetchDescriptor<Account>())

        XCTAssertEqual(fixedDump, 0)

        SeedData.seedIfNeeded(in: context, now: now, calendar: calendar)
        SeedData.seedIfNeeded(in: context, now: now, calendar: calendar)

        let accounts = try context.fetch(FetchDescriptor<Account>())
        let transactions = try context.fetch(FetchDescriptor<Transaction>())
        let transfers = try context.fetch(FetchDescriptor<Transfer>())
        let categories = try context.fetch(FetchDescriptor<FinFlow.Category>())
        let profiles = try context.fetch(FetchDescriptor<UserProfile>())

        XCTAssertEqual(accounts.count, 4)
        XCTAssertEqual(categories.count, 19)
        XCTAssertEqual(profiles.count, 1)
        XCTAssertEqual(transfers.count, 1)

        let total = FinanceCalculator.totalBalance(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        XCTAssertEqual(total, Decimal(28_560))

        let current = FinanceCalculator.monthSummary(
            transactions: transactions,
            containing: now,
            calendar: calendar
        )
        XCTAssertEqual(current.income, Decimal(8_500))
        XCTAssertEqual(current.expense, Decimal(3_240))
        XCTAssertEqual(current.net, Decimal(5_260))
        XCTAssertEqual(current.savingsRate, 5_260.0 / 8_500.0, accuracy: 0.000_001)
        XCTAssertEqual(current.transactionCount, 11)

        let previous = FinanceCalculator.previousMonthSummary(
            transactions: transactions,
            relativeTo: now,
            calendar: calendar
        )
        XCTAssertEqual(previous.income, Decimal(7_800))
        XCTAssertEqual(previous.expense, Decimal(7_600))
        XCTAssertEqual(previous.net, Decimal(200))

        let balances = FinanceCalculator.balances(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        XCTAssertEqual(balances[accountID("招行储蓄卡", in: accounts)], Decimal(25_500))
        XCTAssertEqual(balances[accountID("微信钱包", in: accounts)], Decimal(1_188))
        XCTAssertEqual(balances[accountID("支付宝", in: accounts)], Decimal(1_372))
        XCTAssertEqual(balances[accountID("现金", in: accounts)], Decimal(500))
        XCTAssertTrue(balances.values.allSatisfy { $0 > 0 })

        let recent = FinanceCalculator.recentEntries(
            transactions: transactions,
            transfers: transfers,
            limit: 6
        )
        XCTAssertEqual(recent.count, 6)
        for (lhs, rhs) in zip(recent, recent.dropFirst()) {
            XCTAssertGreaterThanOrEqual(lhs.date, rhs.date)
        }
    }

    private func accountID(_ name: String, in accounts: [Account]) -> UUID {
        accounts.first { $0.name == name }?.id ?? UUID()
    }

    // MARK: Balance and transfer rules

    func testTransferMovesMoneyWithoutChangingIncomeOrExpense() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let calendar = utcCalendar
        let now = makeDate(2026, 12, 15, 12, calendar: calendar)

        let source = Account(
            name: "Source",
            type: .bankCard,
            initialBalance: Decimal(1_000),
            icon: "creditcard.fill",
            colorHex: "#172554"
        )
        let destination = Account(
            name: "Destination",
            type: .wechat,
            initialBalance: Decimal(500),
            icon: "message.fill",
            colorHex: "#10B981"
        )
        context.insert(source)
        context.insert(destination)

        let expense = Transaction(
            amount: Decimal(200),
            kind: .expense,
            date: now,
            note: "Groceries",
            account: source
        )
        let transfer = Transfer(
            amount: Decimal(300),
            date: now,
            note: "Top up",
            fromAccount: source,
            toAccount: destination
        )
        context.insert(expense)
        context.insert(transfer)
        try context.save()

        let accounts = try context.fetch(FetchDescriptor<Account>())
        let transactions = try context.fetch(FetchDescriptor<Transaction>())
        let transfers = try context.fetch(FetchDescriptor<Transfer>())

        let summary = FinanceCalculator.monthSummary(
            transactions: transactions,
            containing: now,
            calendar: calendar
        )
        XCTAssertEqual(summary.income, Decimal.zero)
        XCTAssertEqual(summary.expense, Decimal(200))
        XCTAssertEqual(summary.net, Decimal(-200))
        XCTAssertEqual(summary.transactionCount, 1)

        let balances = FinanceCalculator.balances(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        XCTAssertEqual(balances[source.id], Decimal(500))
        XCTAssertEqual(balances[destination.id], Decimal(800))
        XCTAssertEqual(balances.values.reduce(Decimal.zero, +), Decimal(1_300))
    }

    func testDecimalsAreAggregatedWithoutFloatingPointDrift() {
        let account = Account(
            name: "Precision",
            type: .cash,
            initialBalance: Decimal(1),
            icon: "banknote.fill",
            colorHex: "#F59E0B"
        )
        let amounts = [
            Decimal(string: "0.10")!,
            Decimal(string: "0.20")!,
            Decimal(string: "0.30")!
        ]
        let transactions = amounts.enumerated().map { index, amount in
            Transaction(
                amount: amount,
                kind: .expense,
                date: Date(timeIntervalSince1970: TimeInterval(index)),
                note: "Decimal \(index)",
                account: account
            )
        }

        let summary = FinanceCalculator.summary(
            transactions: transactions,
            start: Date(timeIntervalSince1970: 0),
            end: Date(timeIntervalSince1970: 10)
        )
        XCTAssertEqual(summary.expense, Decimal(string: "0.60"))
        XCTAssertEqual(summary.net, Decimal(string: "-0.60"))

        let total = FinanceCalculator.totalBalance(
            accounts: [account],
            transactions: transactions,
            transfers: []
        )
        XCTAssertEqual(total, Decimal(string: "0.40"))
    }

    func testDeletingTransactionRestoresAccountBalance() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let account = Account(
            name: "Wallet",
            type: .cash,
            initialBalance: Decimal(100),
            icon: "banknote.fill",
            colorHex: "#F59E0B"
        )
        let transaction = Transaction(
            amount: Decimal(40),
            kind: .expense,
            date: .now,
            note: "Test",
            account: account
        )
        context.insert(account)
        context.insert(transaction)
        try context.save()

        var accounts = try context.fetch(FetchDescriptor<Account>())
        var transactions = try context.fetch(FetchDescriptor<Transaction>())
        var transfers = try context.fetch(FetchDescriptor<Transfer>())
        XCTAssertEqual(
            FinanceCalculator.totalBalance(accounts: accounts, transactions: transactions, transfers: transfers),
            Decimal(60)
        )

        context.delete(transaction)
        try context.save()

        accounts = try context.fetch(FetchDescriptor<Account>())
        transactions = try context.fetch(FetchDescriptor<Transaction>())
        transfers = try context.fetch(FetchDescriptor<Transfer>())
        XCTAssertEqual(
            FinanceCalculator.totalBalance(accounts: accounts, transactions: transactions, transfers: transfers),
            Decimal(100)
        )
    }

    // MARK: Trend

    func testSevenDayTrendGroupsByCalendarDayAndExcludesOlderSpend() {
        let calendar = utcCalendar
        let now = makeDate(2026, 12, 15, 20, calendar: calendar)
        let account = Account(
            name: "Trend",
            type: .cash,
            initialBalance: Decimal(0),
            icon: "banknote.fill",
            colorHex: "#F59E0B"
        )
        let transactions = [
            Transaction(amount: Decimal(30), kind: .expense, date: now, note: "today", account: account),
            Transaction(
                amount: Decimal(20),
                kind: .expense,
                date: makeDate(2026, 12, 9, 8, calendar: calendar),
                note: "six days ago",
                account: account
            ),
            Transaction(
                amount: Decimal(50),
                kind: .expense,
                date: makeDate(2026, 12, 8, 8, calendar: calendar),
                note: "seven days ago",
                account: account
            ),
            Transaction(amount: Decimal(999), kind: .income, date: now, note: "income", account: account)
        ]

        let data = FinanceCalculator.spendingTrend(
            transactions: transactions,
            range: .sevenDays,
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(data.points.count, 7)
        XCTAssertEqual(data.total, Decimal(50))
        XCTAssertEqual(data.points.last?.amount, Decimal(30))
        XCTAssertEqual(data.points.first?.amount, Decimal(20))
        XCTAssertEqual(data.startDate, calendar.startOfDay(for: makeDate(2026, 12, 9, calendar: calendar)))
    }

    // MARK: Degraded everyday-spending mode

    func testHomeDegradesWithoutAccountsAndStillCountsEverydaySpending() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let calendar = utcCalendar
        let now = makeDate(2026, 12, 15, 12, calendar: calendar)

        // No Account records: personal assets have not been configured. The
        // existing optional Transaction.account lets everyday bookkeeping work.
        context.insert(
            Transaction(amount: Decimal(500), kind: .income, date: now, note: "日常收入", account: nil)
        )
        context.insert(
            Transaction(amount: Decimal(35), kind: .expense, date: now, note: "午餐", account: nil)
        )
        try context.save()

        let transactions = try context.fetch(FetchDescriptor<Transaction>())
        let viewModel = HomeViewModel(
            accounts: [],
            transactions: transactions,
            transfers: [],
            profile: nil,
            calendar: calendar
        )
        let snapshot = viewModel.snapshot(now: now, masked: false)

        XCTAssertEqual(snapshot.assetMode, .everydaySpending)
        XCTAssertEqual(snapshot.accountCount, 0)
        XCTAssertEqual(snapshot.totalBalance, .zero)
        XCTAssertEqual(snapshot.monthIncome, Decimal(500))
        XCTAssertEqual(snapshot.monthExpense, Decimal(35))
        XCTAssertEqual(snapshot.monthNet, Decimal(465))
        XCTAssertEqual(snapshot.savingsRate, 465.0 / 500.0, accuracy: 0.000_001)
    }
}
