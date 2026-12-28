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
            UserProfile.self,
            Budget.self,
            SavingsGoal.self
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
        let budgets = try context.fetch(FetchDescriptor<Budget>())
        let goals = try context.fetch(FetchDescriptor<SavingsGoal>())

        XCTAssertEqual(accounts.count, 6)
        XCTAssertEqual(categories.count, 19)
        XCTAssertEqual(profiles.count, 1)
        XCTAssertEqual(transfers.count, 1)
        XCTAssertEqual(budgets.count, 3)
        XCTAssertEqual(budgets.filter { $0.category == nil }.count, 1)
        XCTAssertEqual(goals.count, 3)
        let goalSummary = FinanceCalculator.savingsGoalSummary(goals)
        XCTAssertEqual(goalSummary.totalSaved, Decimal(20_500))
        XCTAssertEqual(goalSummary.totalTarget, Decimal(50_000))
        XCTAssertEqual(goalSummary.completedCount, 0)

        let total = FinanceCalculator.totalBalance(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        XCTAssertEqual(total, Decimal(31_760))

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
        XCTAssertEqual(balances[accountID("微信支付", in: accounts)], Decimal(1_188))
        XCTAssertEqual(balances[accountID("支付宝", in: accounts)], Decimal(1_372))
        XCTAssertEqual(balances[accountID("现金", in: accounts)], Decimal(500))
        XCTAssertEqual(balances[accountID("招行信用卡", in: accounts)], Decimal(-1_800))
        XCTAssertEqual(balances[accountID("指数基金", in: accounts)], Decimal(5_000))
        XCTAssertEqual(balances.values.filter { $0 > 0 }.reduce(Decimal.zero, +), Decimal(33_560))
        XCTAssertEqual(balances.values.filter { $0 < 0 }.reduce(Decimal.zero, +), Decimal(-1_800))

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

    func testWalletBalanceOverviewAndCreditCardSnapshotTreatDebtAsLiability() {
        let cash = Account(
            name: "Cash",
            type: .cash,
            initialBalance: Decimal(1_000),
            icon: "banknote.fill",
            colorHex: "#F59E0B"
        )
        let card = Account(
            name: "Credit",
            type: .creditCard,
            initialBalance: Decimal(-200),
            icon: "creditcard",
            colorHex: "#2E3134",
            creditLimit: Decimal(5_000)
        )
        let expense = Transaction(
            amount: Decimal(100),
            kind: .expense,
            date: .now,
            note: "Cash expense",
            account: cash
        )

        let overview = FinanceCalculator.balanceOverview(
            accounts: [cash, card],
            transactions: [expense],
            transfers: []
        )
        XCTAssertEqual(overview.assets, Decimal(900))
        XCTAssertEqual(overview.liabilities, Decimal(200))
        XCTAssertEqual(overview.total, Decimal(700))

        let credit = FinanceCalculator.creditCardSnapshot(balance: Decimal(-200), limit: card.creditLimit)
        XCTAssertEqual(credit.used, Decimal(200))
        XCTAssertEqual(credit.available, Decimal(4_800))
        XCTAssertEqual(credit.due, Decimal(200))
        XCTAssertEqual(credit.utilization ?? -1, 0.04, accuracy: 0.000_001)

        let unlimited = FinanceCalculator.creditCardSnapshot(balance: Decimal(-200), limit: nil)
        XCTAssertNil(unlimited.available)
        XCTAssertNil(unlimited.utilization)
    }

    func testAccountBalanceTrendIncludesEarlierBalanceAndTransferMovement() {
        let calendar = utcCalendar
        let account = Account(
            name: "Trend Account",
            type: .debitCard,
            initialBalance: Decimal(1_000),
            icon: "creditcard.fill",
            colorHex: "#172554"
        )
        let other = Account(
            name: "Other",
            type: .bankCard,
            initialBalance: Decimal(100),
            icon: "wallet.pass",
            colorHex: "#2E3134"
        )
        let now = makeDate(2026, 12, 15, 12, calendar: calendar)
        let beforeStart = Transaction(
            amount: Decimal(100),
            kind: .expense,
            date: makeDate(2026, 12, 12, 12, calendar: calendar),
            note: "before start",
            account: account
        )
        let income = Transaction(
            amount: Decimal(50),
            kind: .income,
            date: makeDate(2026, 12, 14, 12, calendar: calendar),
            note: "income",
            account: account
        )
        let transfer = Transfer(
            amount: Decimal(100),
            date: makeDate(2026, 12, 15, 9, calendar: calendar),
            note: "transfer",
            fromAccount: account,
            toAccount: other
        )

        let trend = FinanceCalculator.accountBalanceTrend(
            account: account,
            transactions: [beforeStart, income],
            transfers: [transfer],
            days: 3,
            endingAt: now,
            calendar: calendar
        )
        XCTAssertEqual(trend.count, 3)
        XCTAssertEqual(trend[0].balance, Decimal(900))
        XCTAssertEqual(trend[1].balance, Decimal(950))
        XCTAssertEqual(trend[2].balance, Decimal(850))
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

    // MARK: Category breakdown, monthly totals and budgets

    func testCategoryBreakdownBudgetStatusAndHistory() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let calendar = utcCalendar
        let now = makeDate(2026, 12, 15, 12, calendar: calendar)
        let bounds = FinanceCalculator.monthBounds(containing: now, calendar: calendar)

        let food = FinFlow.Category(
            name: "餐饮",
            kind: .expense,
            icon: "fork.knife",
            colorHex: "#F97316",
            sortOrder: 0
        )
        let transport = FinFlow.Category(
            name: "交通",
            kind: .expense,
            icon: "tram.fill",
            colorHex: "#3B82F6",
            sortOrder: 1
        )
        context.insert(food)
        context.insert(transport)

        let transactions = [
            Transaction(amount: Decimal(100), kind: .expense, date: now, note: "午餐", category: food),
            Transaction(amount: Decimal(50), kind: .expense, date: now, note: "咖啡", category: food),
            Transaction(amount: Decimal(50), kind: .expense, date: now, note: "地铁", category: transport),
            Transaction(amount: Decimal(1_000), kind: .income, date: now, note: "收入", category: nil),
            Transaction(
                amount: Decimal(999),
                kind: .expense,
                date: makeDate(2026, 11, 20, calendar: calendar),
                note: "上个月",
                category: food
            )
        ]
        for transaction in transactions {
            context.insert(transaction)
        }
        try context.save()

        let breakdown = FinanceCalculator.categoryBreakdown(
            transactions: transactions,
            start: bounds.start,
            end: bounds.end,
            kind: .expense
        )
        XCTAssertEqual(breakdown.map(\.name), ["餐饮", "交通"])
        XCTAssertEqual(breakdown[0].amount, Decimal(150))
        XCTAssertEqual(breakdown[0].share, 0.75, accuracy: 0.000_001)
        XCTAssertEqual(breakdown[1].amount, Decimal(50))

        let over = FinanceCalculator.budgetSnapshot(limit: Decimal(100), spent: Decimal(150))
        XCTAssertEqual(over.status, .exceeded)
        XCTAssertEqual(over.ratio, 1.5, accuracy: 0.000_001)
        XCTAssertEqual(over.progress, 1)
        XCTAssertEqual(over.remaining, Decimal(-50))

        let near = FinanceCalculator.budgetSnapshot(limit: Decimal(100), spent: Decimal(80))
        XCTAssertEqual(near.status, .nearLimit)
        XCTAssertEqual(near.remaining, Decimal(20))

        let onTrack = FinanceCalculator.budgetSnapshot(limit: Decimal(100), spent: Decimal(50))
        XCTAssertEqual(onTrack.status, .onTrack)

        let overall = Budget(amount: Decimal(500), startMonth: bounds.start)
        let foodBudget = Budget(amount: Decimal(100), startMonth: bounds.start, category: food)
        context.insert(overall)
        context.insert(foodBudget)
        try context.save()

        let budgets = [overall, foodBudget]
        let active = FinanceCalculator.activeBudgets(budgets, forMonthContaining: now, calendar: calendar)
        XCTAssertEqual(active.count, 2)
        XCTAssertNil(active.first?.category, "The overall budget is listed first")

        let history = FinanceCalculator.monthlyBudgetHistory(
            budgets: budgets,
            transactions: transactions,
            months: 2,
            endingAt: now,
            calendar: calendar
        )
        XCTAssertEqual(history.count, 2)
        XCTAssertNil(history[0].budget, "A budget starting this month has no history last month")
        XCTAssertEqual(history[1].budget, Decimal(500))
        XCTAssertEqual(history[1].spent, Decimal(200))

        let totals = FinanceCalculator.monthlyTotals(
            transactions: transactions,
            months: 2,
            endingAt: now,
            calendar: calendar
        )
        XCTAssertEqual(totals[0].expense, Decimal(999))
        XCTAssertEqual(totals[1].income, Decimal(1_000))
        XCTAssertEqual(totals[1].expense, Decimal(200))
        XCTAssertEqual(totals[1].net, Decimal(800))
    }

    // MARK: Card kit

    func testCardKitRegistrySearchAndLegacyNameInference() {
        XCTAssertGreaterThanOrEqual(CardIssuerRegistry.all.count, 88)
        XCTAssertEqual(CardIssuerRegistry.issuer(id: "cmb")?.localizedName, "招商银行")
        XCTAssertEqual(CardIssuerRegistry.issuer(id: "hxb")?.localizedName, "华夏银行")
        XCTAssertTrue(CardIssuerRegistry.search("汇丰").contains { $0.id == "hsbc" })
        XCTAssertTrue(CardIssuerRegistry.search("chase").contains { $0.id == "chase" })
        XCTAssertEqual(CardIssuerRegistry.match(name: "招行储蓄卡")?.id, "cmb")
        XCTAssertEqual(CardIssuerRegistry.match(name: "中国建设银行储蓄卡")?.id, "ccb")
        XCTAssertNil(CardIssuerRegistry.match(name: "我的自定义账户"))
    }

    func testBankCardPresentationUsesRealFieldsOnly() {
        let cmb = Account(
            name: "招行储蓄卡",
            type: .debitCard,
            initialBalance: Decimal(1000),
            icon: "creditcard.fill",
            colorHex: "#2E3134",
            lastFourDigits: "8821",
            cardIssuerID: "cmb",
            cardNetworkRaw: "unionpay",
            cardThemeID: "cobalt-orbit"
        )
        let presentation = BankCardPresentation(account: cmb, balance: Decimal(1000))
        XCTAssertEqual(presentation.issuerDisplayName, "招商银行")
        XCTAssertEqual(presentation.network, .unionpay)
        XCTAssertEqual(presentation.theme, .cobaltOrbit)
        XCTAssertEqual(presentation.maskedTail, "•••• 8821")
        XCTAssertEqual(presentation.theme.assetName, "CardThemeCobalt")
        XCTAssertEqual(presentation.issuerLogoAssetName, "BankLogo_cmb")
        XCTAssertEqual(presentation.issuerEnglishName, "CHINA MERCHANTS BANK")
        XCTAssertEqual(CardNetwork.visa.logoAssetName, "NetworkVisa")
        XCTAssertEqual(CardNetwork.unionpay.logoAssetName, "NetworkUnionPay")

        let unknown = Account(
            name: "我的自定义账户",
            type: .custom,
            initialBalance: Decimal(0),
            icon: "wallet.pass.fill",
            colorHex: "#2E3134"
        )
        let unknownPresentation = BankCardPresentation(account: unknown, balance: 0)
        XCTAssertEqual(unknownPresentation.network, .unknown, "Network must never be guessed from a bank name")
        XCTAssertNil(unknownPresentation.maskedTail)

        for theme in CardThemeID.backgroundThemes {
            XCTAssertNotNil(theme.assetName)
        }
    }

    // MARK: Local export

    func testLedgerExportProducesVersionedJSONWithWalletAndTransactions() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let account = Account(
            name: "Export Bank",
            type: .debitCard,
            initialBalance: Decimal(100),
            icon: "creditcard.fill",
            colorHex: "#172554",
            lastFourDigits: "1234",
            currencyCode: "CNY"
        )
        let transaction = Transaction(
            amount: Decimal(25),
            kind: .expense,
            date: .now,
            note: "Export test",
            account: account
        )
        context.insert(UserProfile(displayName: "Exporter"))
        context.insert(account)
        context.insert(transaction)
        try context.save()

        let data = try LedgerExportService.exportData(context: context)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["schemaVersion"] as? Int, 1)
        XCTAssertEqual((object["accounts"] as? [Any])?.count, 1)
        XCTAssertEqual((object["transactions"] as? [Any])?.count, 1)
        XCTAssertEqual((object["savingsGoals"] as? [Any])?.count, 0)
        let exportedAccount = try XCTUnwrap((object["accounts"] as? [[String: Any]])?.first)
        XCTAssertEqual(exportedAccount["lastFourDigits"] as? String, "1234")
    }

    // MARK: Savings goals

    func testSavingsGoalSnapshotHandlesMonthlyPlanCompletionAndOverdueTargets() {
        let calendar = utcCalendar
        let now = makeDate(2026, 12, 15, 12, calendar: calendar)
        let june = makeDate(2027, 6, 1, 12, calendar: calendar)

        let inProgress = FinanceCalculator.savingsGoalSnapshot(
            target: Decimal(6_000),
            saved: Decimal(1_500),
            targetDate: june,
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(inProgress.ratio, 0.25, accuracy: 0.000_001)
        XCTAssertEqual(inProgress.progress, 0.25, accuracy: 0.000_001)
        XCTAssertEqual(inProgress.remaining, Decimal(4_500))
        XCTAssertEqual(inProgress.monthsRemaining, 6)
        XCTAssertEqual(inProgress.monthlyNeeded, Decimal(750))
        XCTAssertFalse(inProgress.isCompleted)

        let completed = FinanceCalculator.savingsGoalSnapshot(
            target: Decimal(6_000),
            saved: Decimal(6_000),
            targetDate: june,
            now: now,
            calendar: calendar
        )
        XCTAssertTrue(completed.isCompleted)
        XCTAssertNil(completed.monthlyNeeded)
        XCTAssertEqual(completed.remaining, .zero)
        XCTAssertEqual(completed.progress, 1)

        let pastDate = makeDate(2026, 11, 1, 12, calendar: calendar)
        let overdue = FinanceCalculator.savingsGoalSnapshot(
            target: Decimal(1_000),
            saved: Decimal(100),
            targetDate: pastDate,
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(overdue.monthsRemaining, 0)
        XCTAssertEqual(overdue.monthlyNeeded, Decimal(900))
        XCTAssertEqual(overdue.remaining, Decimal(900))

        let noDate = FinanceCalculator.savingsGoalSnapshot(
            target: Decimal(1_000),
            saved: Decimal(100),
            targetDate: nil,
            now: now,
            calendar: calendar
        )
        XCTAssertNil(noDate.monthlyNeeded)
        XCTAssertNil(noDate.monthsRemaining)
        XCTAssertEqual(noDate.remaining, Decimal(900))
    }

    func testSavingsGoalSummaryCountsCompletedGoalsAndClampsProgress() {
        let goals = [
            SavingsGoal(name: "A", targetAmount: Decimal(1_000), savedAmount: Decimal(1_200)),
            SavingsGoal(name: "B", targetAmount: Decimal(2_000), savedAmount: Decimal(500))
        ]
        let summary = FinanceCalculator.savingsGoalSummary(goals)
        XCTAssertEqual(summary.count, 2)
        XCTAssertEqual(summary.completedCount, 1)
        XCTAssertEqual(summary.totalTarget, Decimal(3_000))
        XCTAssertEqual(summary.totalSaved, Decimal(1_700))
        XCTAssertEqual(summary.remaining, Decimal(1_300))
        XCTAssertEqual(summary.ratio, 1_700.0 / 3_000.0, accuracy: 0.000_001)
        XCTAssertEqual(summary.progress, 1_700.0 / 3_000.0, accuracy: 0.000_001)

        let over = [
            SavingsGoal(name: "Over", targetAmount: Decimal(100), savedAmount: Decimal(150))
        ]
        XCTAssertEqual(FinanceCalculator.savingsGoalSummary(over).progress, 1)
    }

    // MARK: Receipt recognition parser

    func testReceiptParserExtractsAmountMerchantDateAndCategory() {
        let calendar = utcCalendar
        let now = makeDate(2026, 12, 23, 12, calendar: calendar)
        let lines = [
            "好邻居便利店",
            "2026-12-23 12:30",
            "每日鲜牛奶 12.50",
            "面包 8.00",
            "合计 ¥35.80",
            "谢谢惠顾"
        ]

        let draft = ReceiptParser.parse(lines: lines, now: now, calendar: calendar)
        XCTAssertEqual(draft?.amount, Decimal(string: "35.80"))
        XCTAssertEqual(draft?.note, "好邻居便利店")
        XCTAssertEqual(draft?.suggestedCategoryName, "日常生活")
        let components = calendar.dateComponents([.year, .month, .day], from: draft?.date ?? now)
        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 12)
        XCTAssertEqual(components.day, 23)
    }

    func testReceiptParserPrefersLabeledTotalAndChineseDate() {
        let calendar = utcCalendar
        let now = makeDate(2026, 12, 23, 12, calendar: calendar)
        let lines = [
            "星巴克咖啡",
            "2026年12月20日",
            "拿铁 32.00",
            "实付：¥42.00",
            "合计 68.00"
        ]

        let draft = ReceiptParser.parse(lines: lines, now: now, calendar: calendar)
        XCTAssertEqual(draft?.amount, Decimal(string: "42.00"))
        XCTAssertEqual(draft?.note, "星巴克咖啡")
        XCTAssertEqual(draft?.suggestedCategoryName, "餐饮美食")
        let components = calendar.dateComponents([.year, .month, .day], from: draft?.date ?? now)
        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 12)
        XCTAssertEqual(components.day, 20)
    }

    func testReceiptParserReturnsNilWithoutAmount() {
        let draft = ReceiptParser.parse(lines: ["欢迎光临", "谢谢惠顾"], now: .now, calendar: utcCalendar)
        XCTAssertNil(draft)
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

@MainActor
final class FinFlowLedgerSnapshotTests: XCTestCase {
    func testSnapshotCapturesCardMetadataAndStaysStableAcrossTimestamps() {
        let fixed = Date(timeIntervalSince1970: 1_800_000_000)
        let account = Account(
            name: "招商银行信用卡",
            type: .creditCard,
            initialBalance: Decimal(-1_000),
            icon: "creditcard",
            colorHex: "0B0D12",
            lastFourDigits: "1234",
            currencyCode: "CNY",
            creditLimit: Decimal(50_000),
            isDefaultAccount: true,
            sortOrder: 2,
            cardIssuerID: "cmb",
            cardNetworkRaw: "visa",
            cardThemeID: "obsidian-premium"
        )
        let transaction = Transaction(
            amount: Decimal(250),
            kind: .expense,
            date: fixed,
            note: "购物",
            account: account
        )

        let snapshot = FinFlowLedgerSnapshot.make(
            accounts: [account],
            transactions: [transaction],
            transfers: [],
            profile: nil,
            now: fixed
        )

        XCTAssertEqual(snapshot.version, 1)
        XCTAssertEqual(snapshot.accounts.count, 1)
        let card = snapshot.accounts[0]
        XCTAssertEqual(card.id, account.id.uuidString)
        XCTAssertEqual(card.type, "creditCard")
        XCTAssertEqual(card.balance, "-1250")
        XCTAssertEqual(card.initialBalance, "-1000")
        XCTAssertEqual(card.currency, "CNY")
        XCTAssertEqual(card.lastFour, "1234")
        XCTAssertEqual(card.issuerId, "cmb")
        XCTAssertEqual(card.issuerName, "招商银行")
        XCTAssertEqual(card.network, "visa")
        XCTAssertEqual(card.themeId, "obsidian-premium")
        XCTAssertEqual(card.creditLimit, "50000")
        XCTAssertEqual(card.transactionCount, 1)
        XCTAssertTrue(card.isDefault)
        XCTAssertEqual(card.sortOrder, 2)
        XCTAssertEqual(snapshot.summary.totalBalance, "-1250")
        XCTAssertEqual(snapshot.summary.assets, "0")
        XCTAssertEqual(snapshot.summary.liabilities, "1250")

        let later = FinFlowLedgerSnapshot.make(
            accounts: [account],
            transactions: [transaction],
            transfers: [],
            profile: nil,
            now: fixed.addingTimeInterval(3_600)
        )
        XCTAssertNotEqual(snapshot.syncedAt, later.syncedAt)
        XCTAssertEqual(snapshot.fingerprint, later.fingerprint)

        let metadata = snapshot.metadataObject
        XCTAssertNotNil(metadata)
        let ledgerAccounts = metadata?["accounts"] as? [[String: Any]]
        XCTAssertEqual(ledgerAccounts?.count, 1)
        XCTAssertEqual(ledgerAccounts?.first?["issuerId"] as? String, "cmb")
        XCTAssertEqual(ledgerAccounts?.first?["lastFour"] as? String, "1234")

        account.name = "招商银行白金卡"
        let renamed = FinFlowLedgerSnapshot.make(
            accounts: [account],
            transactions: [transaction],
            transfers: [],
            profile: nil,
            now: fixed
        )
        XCTAssertNotEqual(snapshot.fingerprint, renamed.fingerprint)
        XCTAssertEqual(renamed.accounts.first?.name, "招商银行白金卡")
    }

    func testSnapshotDecodesBackFromMetadataPayload() throws {
        let account = Account(
            name: "汇丰银行",
            type: .debitCard,
            initialBalance: Decimal(10_000),
            icon: "creditcard.fill",
            colorHex: "#2E3134",
            lastFourDigits: "5620",
            currencyCode: "CNY",
            cardIssuerID: "hsbc",
            cardNetworkRaw: "mastercard"
        )
        let snapshot = FinFlowLedgerSnapshot.make(
            accounts: [account],
            transactions: [],
            transfers: [],
            profile: nil
        )
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(FinFlowLedgerSnapshot.self, from: data)
        XCTAssertEqual(decoded, snapshot)
        XCTAssertEqual(decoded.accounts.first?.name, "汇丰银行")
        XCTAssertEqual(decoded.accounts.first?.lastFour, "5620")
    }
}

// MARK: - Payment auto record and brand card themes

@MainActor
final class PaymentAutoRecordTests: XCTestCase {
    func testParsesWeChatPaymentAsExpense() throws {
        let payment = try FinFlowPaymentParser.parse("微信支付：消费 ¥28.50，商户：瑞幸咖啡")
        XCTAssertEqual(payment.amount, Decimal(string: "28.50"))
        XCTAssertEqual(payment.kind, .expense)
        XCTAssertEqual(payment.channel, .wechat)
        XCTAssertEqual(payment.merchant, "瑞幸咖啡")
    }

    func testParsesAlipayReceiptAsIncome() throws {
        let payment = try FinFlowPaymentParser.parse("支付宝收款 128.00 元，交易对方：张三")
        XCTAssertEqual(payment.amount, Decimal(128))
        XCTAssertEqual(payment.kind, .income)
        XCTAssertEqual(payment.channel, .alipay)
    }

    func testParsesBankMessageWithCardTail() throws {
        let payment = try FinFlowPaymentParser.parse("招商银行：您尾号1234的卡消费人民币66.00元")
        XCTAssertEqual(payment.amount, Decimal(66))
        XCTAssertEqual(payment.kind, .expense)
        XCTAssertEqual(payment.channel, .bank)
        XCTAssertEqual(payment.cardTail, "1234")
    }

    func testRejectsTextWithoutAmount() {
        XCTAssertThrowsError(try FinFlowPaymentParser.parse("微信支付消费成功")) { error in
            XCTAssertEqual(error as? PaymentParseError, .noAmount)
        }
    }

    func testBrandThemesResolveForBanksAndWallets() {
        XCTAssertEqual(CardThemeID.defaultTheme(for: .wechat, issuer: nil), .wechat)
        XCTAssertEqual(CardThemeID.defaultTheme(for: .alipay, issuer: nil), .alipay)
        XCTAssertEqual(CardThemeID(rawValue: "icbc-red")?.palette?.pattern, .arcs)
        XCTAssertEqual(CardThemeID(rawValue: "wechat")?.palette?.pattern, .bubbles)
        let icbc = CardIssuerRegistry.all.first { $0.id == "icbc" }
        XCTAssertEqual(icbc?.defaultThemeID, "icbc-red")
        for theme in CardThemeID.proceduralThemes {
            XCTAssertNotNil(theme.palette, "\(theme.rawValue) must have a palette")
            XCTAssertNil(theme.assetName)
        }
        let wechatAccount = Account(
            name: "微信支付",
            type: .wechat,
            initialBalance: 0,
            icon: "message.fill",
            colorHex: "#12BE63"
        )
        let presentation = BankCardPresentation(account: wechatAccount, balance: 0)
        XCTAssertEqual(presentation.theme, .wechat)
    }
}

// MARK: - Incremental auto record module

@MainActor
final class AutoRecordModuleTests: XCTestCase {
    private var previousEnabled: Any?
    private var previousScreenshotEnabled: Any?

    override func setUp() {
        super.setUp()
        previousEnabled = UserDefaults.standard.object(forKey: FinFlowAutoRecordService.enabledKey)
        previousScreenshotEnabled = UserDefaults.standard.object(forKey: FinFlowAutoRecordEngine.screenshotToggleKey)
        UserDefaults.standard.set(true, forKey: FinFlowAutoRecordService.enabledKey)
        UserDefaults.standard.set(true, forKey: FinFlowAutoRecordEngine.screenshotToggleKey)
    }

    override func tearDown() {
        if let previousEnabled {
            UserDefaults.standard.set(previousEnabled, forKey: FinFlowAutoRecordService.enabledKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FinFlowAutoRecordService.enabledKey)
        }
        if let previousScreenshotEnabled {
            UserDefaults.standard.set(previousScreenshotEnabled, forKey: FinFlowAutoRecordEngine.screenshotToggleKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FinFlowAutoRecordEngine.screenshotToggleKey)
        }
        super.tearDown()
    }

    private func makeAutoRecordContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: FinFlowSchema.schema,
            isStoredInMemoryOnly: true
        )
        return try ModelContainer(for: FinFlowSchema.schema, configurations: [configuration])
    }

    private func insertCardPair(into context: ModelContext) throws -> (Account, Account) {
        let issuer = CardIssuerRegistry.issuer(id: "cmb")
        let first = Account(
            name: "招行工资卡",
            type: .debitCard,
            initialBalance: 1000,
            icon: "creditcard",
            colorHex: "#2E3134",
            lastFourDigits: "1234",
            cardIssuerID: "cmb",
            cardThemeID: CardThemeID.defaultTheme(for: .debitCard, issuer: issuer).rawValue,
            bankName: "招商银行"
        )
        let second = Account(
            name: "招行信用卡",
            type: .creditCard,
            initialBalance: 0,
            icon: "creditcard",
            colorHex: "#2E3134",
            lastFourDigits: "5678",
            cardIssuerID: "cmb",
            cardThemeID: CardThemeID.defaultTheme(for: .creditCard, issuer: issuer).rawValue,
            bankName: "招商银行"
        )
        context.insert(first)
        context.insert(second)
        context.insert(CardTailMapping(bankName: "招商银行", tailNumber: "1234", accountID: first.id, cardType: "借记卡"))
        context.insert(CardTailMapping(bankName: "招商银行", tailNumber: "5678", accountID: second.id, cardType: "信用卡"))
        try context.save()
        return (first, second)
    }

    private func transactions(in context: ModelContext) -> [Transaction] {
        (try? context.fetch(FetchDescriptor<Transaction>())) ?? []
    }

    func testSameBankTwoCardsRouteByTailAndMissingTailQueuesPending() throws {
        let container = try makeAutoRecordContainer()
        let context = container.mainContext
        let (first, second) = try insertCardPair(into: context)

        let firstOutcome = FinFlowAutoRecordEngine.processText(
            "招商银行：您尾号1234的卡消费人民币66.00元，商户：美团",
            in: context
        )
        XCTAssertEqual(firstOutcome.state, .recorded)
        XCTAssertEqual(firstOutcome.accountName, first.name)
        XCTAssertEqual(transactions(in: context).count, 1)
        XCTAssertEqual(transactions(in: context).first?.kind, .expense)

        let secondOutcome = FinFlowAutoRecordEngine.processText(
            "招商银行：您尾号5678的卡支出人民币88.00元",
            in: context
        )
        XCTAssertEqual(secondOutcome.state, .recorded)
        XCTAssertEqual(secondOutcome.accountName, second.name)
        XCTAssertEqual(transactions(in: context).count, 2)
        // The 88.00 entry must be attached to the second card's account.
        let secondTransaction = transactions(in: context).first(where: { $0.amount == 88 })
        XCTAssertEqual(secondTransaction?.account?.id, second.id)
        XCTAssertEqual(secondTransaction?.source, .bankSMS)

        let unknownTail = FinFlowAutoRecordEngine.processText(
            "招商银行：您尾号9999的卡消费人民币12.00元",
            in: context
        )
        XCTAssertEqual(unknownTail.state, .pending)
        XCTAssertNil(unknownTail.accountName)
        XCTAssertEqual(transactions(in: context).count, 2, "Unknown tail must not be forced into any account")

        let missingTail = FinFlowAutoRecordEngine.processText(
            "招商银行：您消费人民币10.00元",
            in: context
        )
        XCTAssertEqual(missingTail.state, .pending)
        XCTAssertEqual(transactions(in: context).count, 2)
        XCTAssertEqual(FinFlowAutoRecordEngine.fetchPending(in: context).filter { $0.status == .pending }.count, 2)
        XCTAssertTrue(FinFlowAutoRecordEngine.fetchPending(in: context).contains(where: { $0.reason == .missingTail }))
        XCTAssertTrue(FinFlowAutoRecordEngine.fetchPending(in: context).contains(where: { $0.reason == .unknownTail }))
    }

    func testSameSMSIsIdempotent() throws {
        let container = try makeAutoRecordContainer()
        let context = container.mainContext
        _ = try insertCardPair(into: context)

        let sms = "招商银行：您尾号1234的卡消费人民币38.50元，商户：瑞幸咖啡"
        let first = FinFlowAutoRecordEngine.processText(sms, in: context)
        let second = FinFlowAutoRecordEngine.processText(sms, in: context)
        XCTAssertEqual(first.state, .recorded)
        XCTAssertEqual(second.state, .duplicate)
        XCTAssertEqual(transactions(in: context).count, 1)
        XCTAssertEqual(transactions(in: context).first?.amount, Decimal(string: "38.50"))
    }

    func testAutomationToggleOffWritesNothing() throws {
        let container = try makeAutoRecordContainer()
        let context = container.mainContext
        _ = try insertCardPair(into: context)
        UserDefaults.standard.set(false, forKey: FinFlowAutoRecordService.enabledKey)

        let outcome = FinFlowAutoRecordEngine.processText(
            "招商银行：您尾号1234的卡消费人民币66.00元",
            in: context
        )
        XCTAssertEqual(outcome.state, .disabled)
        XCTAssertTrue(transactions(in: context).isEmpty)
        XCTAssertTrue(FinFlowAutoRecordEngine.fetchPending(in: context).isEmpty)
    }

    func testBillCSVPreviewAndRepeatImportDeduplicates() throws {
        let container = try makeAutoRecordContainer()
        let context = container.mainContext
        let account = Account(
            name: "微信支付",
            type: .wechat,
            initialBalance: 0,
            icon: "message.fill",
            colorHex: "#12BE63"
        )
        context.insert(account)
        context.insert(Category(name: "餐饮美食", kind: .expense, icon: "fork.knife", colorHex: "#FFAD42", isDefault: true))
        context.insert(Category(name: "购物消费", kind: .expense, icon: "bag.fill", colorHex: "#FF5C9A", isDefault: false, sortOrder: 1))
        context.insert(Category(name: "其他收入", kind: .income, icon: "plus.circle.fill", colorHex: "#8A97A8", isDefault: true))
        try context.save()

        let csv = """
        微信支付账单明细
        导出时间：2026-12-01
        ----------------------
        交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注
        2026-11-01 12:30:00,商户消费,瑞幸咖啡,生椰拿铁,支出,¥28.50,零钱,支付成功,WX001,M001,
        2026-11-02 09:00:00,转账,张三,转账,收入,¥100.00,零钱,已收钱,WX002,M002,
        2026-11-03 10:00:00,商户消费,美团,外卖,支出,¥38.00,零钱,支付成功,WX003,M003,
        """
        var data = Data([0xEF, 0xBB, 0xBF])
        data.append(Data(csv.utf8))

        let preview = try FinFlowAutoRecordEngine.previewBill(
            data: data,
            source: .wechatBill,
            fileName: "wechat.csv",
            accountID: account.id,
            in: context
        )
        XCTAssertEqual(preview.newRows.count, 3)
        XCTAssertEqual(preview.duplicateCount, 0)
        XCTAssertEqual(preview.failedCount, 0)
        XCTAssertEqual(preview.totalIncome, 100)
        XCTAssertEqual(preview.totalExpense, Decimal(string: "66.50"))
        XCTAssertTrue(preview.encodingName.contains("UTF-8"))

        let batch = try FinFlowAutoRecordEngine.commitBill(preview, in: context)
        XCTAssertEqual(batch.newCount, 3)
        XCTAssertEqual(batch.duplicateCount, 0)
        XCTAssertTrue(batch.rawFileDeleted)
        XCTAssertEqual(transactions(in: context).count, 3)
        XCTAssertTrue(transactions(in: context).allSatisfy { $0.source == .wechatBill && $0.status == .confirmed })
        XCTAssertTrue(transactions(in: context).allSatisfy { $0.category != nil })

        let secondPreview = try FinFlowAutoRecordEngine.previewBill(
            data: data,
            source: .wechatBill,
            fileName: "wechat.csv",
            accountID: account.id,
            in: context
        )
        XCTAssertEqual(secondPreview.newRows.count, 0)
        XCTAssertEqual(secondPreview.duplicateCount, 3)
        let secondBatch = try FinFlowAutoRecordEngine.commitBill(secondPreview, in: context)
        XCTAssertEqual(secondBatch.newCount, 0)
        XCTAssertEqual(secondBatch.duplicateCount, 3)
        XCTAssertEqual(transactions(in: context).count, 3)
    }

    func testOrderTextParserExtractsAmountMerchantAndMethod() throws {
        let result = try FinFlowOrderTextParser.parse(
            "支付成功\n瑞幸咖啡\n¥28.50\n微信支付\n2026-11-01 12:30"
        )
        XCTAssertEqual(result.amount, Decimal(string: "28.50"))
        XCTAssertEqual(result.kind, .expense)
        XCTAssertEqual(result.merchant, "瑞幸咖啡")
        XCTAssertEqual(result.paymentMethod, "微信支付")
    }

    func testInvalidScreenshotQueuesPendingOnceAndDoesNotCrash() async throws {
        let container = try makeAutoRecordContainer()
        let context = container.mainContext
        let data = Data("not-an-image".utf8)
        let first = await FinFlowAutoRecordEngine.processScreenshot(imageData: data, in: context)
        XCTAssertEqual(first.state, .pending)
        XCTAssertEqual(FinFlowAutoRecordEngine.pendingCount(in: context), 1)
        let records = try context.fetch(FetchDescriptor<ScreenshotParseRecord>())
        XCTAssertEqual(records.count, 1)
        XCTAssertFalse(records[0].isDuplicate)
        XCTAssertEqual(records[0].status, .pending)

        let second = await FinFlowAutoRecordEngine.processScreenshot(imageData: data, in: context)
        XCTAssertEqual(second.state, .duplicate)
        XCTAssertEqual(FinFlowAutoRecordEngine.pendingCount(in: context), 1)
        let recordCountAfter = try context.fetch(FetchDescriptor<ScreenshotParseRecord>()).count
        XCTAssertEqual(recordCountAfter, 1)
    }

    func testBalanceCalibrationCreatesAdjustmentAndMatchesActualBalance() throws {
        let container = try makeAutoRecordContainer()
        let context = container.mainContext
        let account = Account(
            name: "现金",
            type: .cash,
            initialBalance: 100,
            icon: "banknote",
            colorHex: "#F59E0B"
        )
        context.insert(account)
        try context.save()

        let adjustment = try FinFlowAutoRecordEngine.calibrate(
            account: account,
            actualBalance: 80,
            in: context
        )
        XCTAssertEqual(adjustment.expectedBalance, 100)
        XCTAssertEqual(adjustment.actualBalance, 80)
        XCTAssertEqual(adjustment.difference, -20)
        XCTAssertNotNil(adjustment.transactionID)
        let adjustmentCount = try context.fetch(FetchDescriptor<BalanceAdjustment>()).count
        XCTAssertEqual(adjustmentCount, 1)
        XCTAssertEqual(transactions(in: context).count, 1)
        XCTAssertEqual(transactions(in: context).first?.source, .balanceAdjustment)
        XCTAssertEqual(transactions(in: context).first?.kind, .expense)

        let allAccounts = try context.fetch(FetchDescriptor<Account>())
        let allTransactions = try context.fetch(FetchDescriptor<Transaction>())
        let transfers = try context.fetch(FetchDescriptor<Transfer>())
        let balances = FinanceCalculator.balances(
            accounts: allAccounts,
            transactions: allTransactions,
            transfers: transfers
        )
        XCTAssertEqual(balances[account.id], 80)
        XCTAssertNotNil(account.lastCalibratedAt)
    }
}
