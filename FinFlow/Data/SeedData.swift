import Foundation
import SwiftData

/// Creates the local sample ledger on first launch. It uses the same entities and
/// calculation rules as user-entered data; nothing here is hard-coded into the UI.
///
/// Sample totals: net balance ¥31,760.00 (assets ¥33,560.00 − credit debt
/// ¥1,800.00), this month income ¥8,500.00, expense ¥3,240.00, net ¥5,260.00,
/// previous month net ¥200.00.
enum SeedData {
    private struct CategorySeed {
        let name: String
        let icon: String
        let colorHex: String
        let isDefault: Bool
    }

    static func seedIfNeeded(
        in context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        do {
            let existingAccounts = try context.fetchCount(FetchDescriptor<Account>())
            let existingProfiles = try context.fetchCount(FetchDescriptor<UserProfile>())
            // A profile acts as a "store initialised" marker so clearing accounts later
            // never resurrects the sample ledger.
            if existingAccounts > 0 || existingProfiles > 0 {
                return
            }
        } catch {
            return
        }

        // Accounts: opening balances total ¥26,300.00 (including -¥1,800
        // outstanding credit-card debt). Only the last four digits are stored.
        let bank = Account(
            name: "招行储蓄卡",
            type: .debitCard,
            initialBalance: Decimal(20_000),
            icon: "creditcard.fill",
            colorHex: "#172554",
            note: "工资卡",
            createdAt: now.addingTimeInterval(-40),
            lastFourDigits: "8821",
            currencyCode: "CNY",
            connectionStatus: .manual,
            providerName: "Manual",
            lastSyncedAt: now,
            dataFreshness: .manual,
            isDefaultAccount: true,
            sortOrder: 0,
            cardIssuerID: "cmb",
            cardNetworkRaw: "unionpay",
            cardThemeID: "heritage-red"
        )
        let wechat = Account(
            name: "微信支付",
            type: .wechat,
            initialBalance: Decimal(1_100),
            icon: "message.fill",
            colorHex: "#25C8ED",
            note: "日常小额支付",
            createdAt: now.addingTimeInterval(-30),
            lastFourDigits: "1024",
            currencyCode: "CNY",
            connectionStatus: .manual,
            providerName: "Manual",
            lastSyncedAt: now,
            dataFreshness: .manual,
            sortOrder: 0,
            cardThemeID: "emerald-architecture"
        )
        let alipay = Account(
            name: "支付宝",
            type: .alipay,
            initialBalance: Decimal(1_500),
            icon: "yensign.circle.fill",
            colorHex: "#2563EB",
            note: "线上消费与兼职收入",
            createdAt: now.addingTimeInterval(-20),
            lastFourDigits: "7712",
            currencyCode: "CNY",
            connectionStatus: .manual,
            providerName: "Manual",
            lastSyncedAt: now,
            dataFreshness: .manual,
            sortOrder: 1,
            cardThemeID: "cobalt-orbit"
        )
        let cash = Account(
            name: "现金",
            type: .cash,
            initialBalance: Decimal(500),
            icon: "banknote.fill",
            colorHex: "#F59E0B",
            note: "备用现金",
            createdAt: now.addingTimeInterval(-10),
            currencyCode: "CNY",
            connectionStatus: .manual,
            providerName: "Manual",
            lastSyncedAt: now,
            dataFreshness: .manual,
            sortOrder: 0,
            cardThemeID: "titanium-platinum"
        )
        let credit = Account(
            name: "招行信用卡",
            type: .creditCard,
            initialBalance: Decimal(-1_800),
            icon: "creditcard",
            colorHex: "#2E3134",
            note: "日常消费",
            createdAt: now.addingTimeInterval(-15),
            lastFourDigits: "6621",
            currencyCode: "CNY",
            connectionStatus: .manual,
            providerName: "Manual",
            lastSyncedAt: now,
            dataFreshness: .manual,
            creditLimit: Decimal(20_000),
            sortOrder: 1,
            cardIssuerID: "cmb",
            cardNetworkRaw: "visa",
            cardThemeID: "obsidian-premium"
        )
        let investment = Account(
            name: "指数基金",
            type: .investment,
            initialBalance: Decimal(5_000),
            icon: "chart.line.uptrend.xyaxis",
            colorHex: "#2A57D6",
            note: "长期定投",
            createdAt: now.addingTimeInterval(-12),
            currencyCode: "CNY",
            connectionStatus: .manual,
            providerName: "Manual",
            lastSyncedAt: now,
            dataFreshness: .manual,
            sortOrder: 0,
            cardThemeID: "graphite-facets"
        )
        let accounts = [bank, wechat, alipay, cash, credit, investment]
        for account in accounts {
            context.insert(account)
        }

        // Expense categories.
        let expenseSeeds: [CategorySeed] = [
            .init(name: "餐饮美食", icon: "fork.knife", colorHex: "#FFAD42", isDefault: true),
            .init(name: "交通出行", icon: "tram.fill", colorHex: "#3478F6", isDefault: false),
            .init(name: "购物消费", icon: "bag.fill", colorHex: "#FF5C9A", isDefault: false),
            .init(name: "日常生活", icon: "basket.fill", colorHex: "#5AC8FA", isDefault: false),
            .init(name: "娱乐休闲", icon: "gamecontroller.fill", colorHex: "#9A70FF", isDefault: false),
            .init(name: "住房缴费", icon: "house.fill", colorHex: "#6C7BFF", isDefault: false),
            .init(name: "医疗健康", icon: "cross.case.fill", colorHex: "#25C8ED", isDefault: false),
            .init(name: "教育学习", icon: "book.fill", colorHex: "#2A57D6", isDefault: false),
            .init(name: "数码电子", icon: "laptopcomputer", colorHex: "#4FA3FF", isDefault: false),
            .init(name: "旅游旅行", icon: "airplane", colorHex: "#6C7BFF", isDefault: false),
            .init(name: "人情往来", icon: "gift.fill", colorHex: "#FF8F6B", isDefault: false),
            .init(name: "其他支出", icon: "ellipsis.circle.fill", colorHex: "#8A97A8", isDefault: false)
        ]

        // Income categories.
        let incomeSeeds: [CategorySeed] = [
            .init(name: "工资收入", icon: "banknote.fill", colorHex: "#0E8BD8", isDefault: true),
            .init(name: "奖金补贴", icon: "rosette", colorHex: "#FFAD42", isDefault: false),
            .init(name: "兼职收入", icon: "briefcase.fill", colorHex: "#3478F6", isDefault: false),
            .init(name: "投资收益", icon: "chart.line.uptrend.xyaxis", colorHex: "#25C8ED", isDefault: false),
            .init(name: "生活费", icon: "wallet.pass.fill", colorHex: "#9A70FF", isDefault: false),
            .init(name: "转账收入", icon: "arrow.left.arrow.right.circle.fill", colorHex: "#2A57D6", isDefault: false),
            .init(name: "其他收入", icon: "plus.circle.fill", colorHex: "#8A97A8", isDefault: false)
        ]

        var categoryByName: [String: Category] = [:]
        for (index, seed) in expenseSeeds.enumerated() {
            let category = Category(
                name: seed.name,
                kind: .expense,
                icon: seed.icon,
                colorHex: seed.colorHex,
                isDefault: seed.isDefault,
                sortOrder: index,
                createdAt: now.addingTimeInterval(Double(index) * 0.001)
            )
            context.insert(category)
            categoryByName[seed.name] = category
        }
        for (index, seed) in incomeSeeds.enumerated() {
            let category = Category(
                name: seed.name,
                kind: .income,
                icon: seed.icon,
                colorHex: seed.colorHex,
                isDefault: seed.isDefault,
                sortOrder: index,
                createdAt: now.addingTimeInterval(Double(index) * 0.001)
            )
            context.insert(category)
            categoryByName[seed.name] = category
        }

        let profile = UserProfile(displayName: "林溪", currencyCode: "CNY", createdAt: now)
        context.insert(profile)

        var insertionIndex = 0
        func createdAt() -> Date {
            insertionIndex += 1
            return now.addingTimeInterval(-1 + Double(insertionIndex) * 0.001)
        }

        func addTransaction(
            _ amount: Decimal,
            _ kind: TransactionKind,
            note: String,
            category name: String,
            account: Account,
            date: Date,
            tags: [String] = []
        ) {
            let transaction = Transaction(
                amount: amount,
                kind: kind,
                date: date,
                note: note,
                tags: tags,
                account: account,
                category: categoryByName[name],
                createdAt: createdAt()
            )
            context.insert(transaction)
        }

        // MARK: Previous month — net +¥200.00 (income ¥7,800.00, expense ¥7,600.00)

        addTransaction(
            Decimal(7_800), .income,
            note: "工资到账",
            category: "工资收入",
            account: bank,
            date: previousMonthDate(day: 5, hour: 9, minute: 0, now: now, calendar: calendar),
            tags: ["工资"]
        )
        addTransaction(
            Decimal(2_200), .expense,
            note: "房租",
            category: "住房缴费",
            account: bank,
            date: previousMonthDate(day: 2, hour: 10, minute: 0, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(320), .expense,
            note: "工作日午餐",
            category: "餐饮美食",
            account: bank,
            date: previousMonthDate(day: 4, hour: 12, minute: 10, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(380), .expense,
            note: "周末聚餐",
            category: "餐饮美食",
            account: bank,
            date: previousMonthDate(day: 8, hour: 19, minute: 5, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(280), .expense,
            note: "外卖",
            category: "餐饮美食",
            account: bank,
            date: previousMonthDate(day: 15, hour: 12, minute: 40, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(320), .expense,
            note: "朋友聚餐",
            category: "餐饮美食",
            account: bank,
            date: previousMonthDate(day: 22, hour: 19, minute: 30, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(1_500), .expense,
            note: "家电",
            category: "购物消费",
            account: bank,
            date: previousMonthDate(day: 10, hour: 20, minute: 15, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(500), .expense,
            note: "通勤交通",
            category: "交通出行",
            account: bank,
            date: previousMonthDate(day: 12, hour: 8, minute: 20, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(700), .expense,
            note: "电影与聚会",
            category: "娱乐休闲",
            account: bank,
            date: previousMonthDate(day: 14, hour: 21, minute: 0, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(400), .expense,
            note: "日用品",
            category: "日常生活",
            account: bank,
            date: previousMonthDate(day: 16, hour: 18, minute: 25, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(300), .expense,
            note: "门诊",
            category: "医疗健康",
            account: bank,
            date: previousMonthDate(day: 18, hour: 10, minute: 30, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(400), .expense,
            note: "线上课程",
            category: "教育学习",
            account: bank,
            date: previousMonthDate(day: 20, hour: 15, minute: 0, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(300), .expense,
            note: "杂项支出",
            category: "其他支出",
            account: bank,
            date: previousMonthDate(day: 25, hour: 11, minute: 10, now: now, calendar: calendar)
        )

        // MARK: Current month — income ¥8,500.00, expense ¥3,240.00, net ¥5,260.00

        addTransaction(
            Decimal(8_000), .income,
            note: "工资到账",
            category: "工资收入",
            account: bank,
            date: currentMonthDate(day: 5, hour: 9, minute: 15, now: now, calendar: calendar),
            tags: ["工资"]
        )
        addTransaction(
            Decimal(500), .income,
            note: "设计兼职",
            category: "兼职收入",
            account: alipay,
            date: currentMonthDate(day: 10, hour: 14, minute: 30, now: now, calendar: calendar),
            tags: ["兼职"]
        )
        addTransaction(
            Decimal(2_200), .expense,
            note: "房租",
            category: "住房缴费",
            account: bank,
            date: currentMonthDate(day: 2, hour: 9, minute: 0, now: now, calendar: calendar),
            tags: ["住房"]
        )
        addTransaction(
            Decimal(83), .expense,
            note: "超市食材",
            category: "餐饮美食",
            account: wechat,
            date: currentMonthDate(day: 3, hour: 18, minute: 40, now: now, calendar: calendar),
            tags: ["餐饮"]
        )
        addTransaction(
            Decimal(62), .expense,
            note: "周末聚餐",
            category: "餐饮美食",
            account: alipay,
            date: currentMonthDate(day: 4, hour: 19, minute: 20, now: now, calendar: calendar),
            tags: ["餐饮"]
        )
        addTransaction(
            Decimal(48), .expense,
            note: "晚餐",
            category: "餐饮美食",
            account: wechat,
            date: currentMonthDate(day: 6, hour: 12, minute: 35, now: now, calendar: calendar),
            tags: ["餐饮"]
        )
        addTransaction(
            Decimal(180), .expense,
            note: "地铁与打车",
            category: "交通出行",
            account: alipay,
            date: currentMonthDate(day: 7, hour: 8, minute: 15, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(386), .expense,
            note: "冬季外套",
            category: "购物消费",
            account: alipay,
            date: currentMonthDate(day: 8, hour: 20, minute: 10, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(126), .expense,
            note: "电影票",
            category: "娱乐休闲",
            account: wechat,
            date: currentMonthDate(day: 9, hour: 21, minute: 0, now: now, calendar: calendar)
        )
        addTransaction(
            Decimal(35), .expense,
            note: "午餐",
            category: "餐饮美食",
            account: wechat,
            date: currentMonthDate(day: 10, hour: 12, minute: 20, now: now, calendar: calendar),
            tags: ["餐饮"]
        )
        addTransaction(
            Decimal(120), .expense,
            note: "日用品",
            category: "日常生活",
            account: wechat,
            date: currentMonthDate(day: 10, hour: 18, minute: 5, now: now, calendar: calendar)
        )

        // A transfer changes two balances and never changes income or expense totals.
        let transfer = Transfer(
            amount: Decimal(500),
            date: currentMonthDate(day: 9, hour: 10, minute: 0, now: now, calendar: calendar),
            note: "本月生活费",
            fromAccount: bank,
            toAccount: wechat,
            createdAt: createdAt()
        )
        context.insert(transfer)

        // Seed accounts declare a manual snapshot. The derived balance remains
        // the source of truth after any later transaction or transfer.
        let seededTransactions = (try? context.fetch(FetchDescriptor<Transaction>())) ?? []
        let seededTransfers = (try? context.fetch(FetchDescriptor<Transfer>())) ?? []
        let seededBalances = FinanceCalculator.balances(
            accounts: accounts,
            transactions: seededTransactions,
            transfers: seededTransfers
        )
        for account in accounts {
            account.lastBalance = seededBalances[account.id] ?? account.initialBalance
            account.lastSyncedAt = now
        }

        // Recurring monthly budgets: overall + two category budgets. The seed
        // amounts intentionally leave the overall and shopping budgets close to
        // their limits so the alert state is visible on a fresh install.
        let budgetStart = FinanceCalculator.monthBounds(containing: now, calendar: calendar).start
        let budgetSeeds: [(category: String?, amount: Decimal)] = [
            (nil, Decimal(3_800)),
            ("餐饮美食", Decimal(300)),
            ("购物消费", Decimal(450))
        ]
        for (index, seed) in budgetSeeds.enumerated() {
            let budget = Budget(
                amount: seed.amount,
                startMonth: budgetStart,
                category: seed.category.flatMap { categoryByName[$0] },
                createdAt: createdAt().addingTimeInterval(Double(index) * 0.0001)
            )
            context.insert(budget)
        }

        // Sample savings goals. `savedAmount` is a manual planning figure and
        // does not alter any account balance or ledger total.
        let goalSeeds: [(name: String, target: Decimal, saved: Decimal, monthsAhead: Int?, icon: String, note: String)] = [
            ("旅行基金", Decimal(8_000), Decimal(3_200), 5, "airplane", "计划一次长途旅行"),
            ("应急储备金", Decimal(30_000), Decimal(12_500), nil, "shield.lefthalf.filled", "覆盖约 6 个月的基本开销"),
            ("新电脑", Decimal(12_000), Decimal(4_800), 8, "laptopcomputer", "替换使用多年的旧电脑")
        ]
        for seed in goalSeeds {
            let targetDate = seed.monthsAhead.flatMap {
                calendar.date(byAdding: .month, value: $0, to: now)
            }
            let goal = SavingsGoal(
                name: seed.name,
                targetAmount: seed.target,
                savedAmount: seed.saved,
                targetDate: targetDate,
                icon: seed.icon,
                note: seed.note,
                createdAt: createdAt()
            )
            context.insert(goal)
        }

        do {
            try context.save()
        } catch {
            assertionFailure("FinFlow seed data could not be saved.")
        }
    }

    // MARK: Colour migration

    /// Rewrites legacy emerald/teal colours stored in SwiftData to the current
    /// non-green palette. Only `colorHex` changes; balances, notes and
    /// relationships are untouched. The migration is idempotent and runs on
    /// every launch so older stores are cleaned without wiping user data.
    static func migrateGreenColors(in context: ModelContext) {
        let categoryNames: [String: String] = [
            "日常生活": "#5AC8FA",
            "旅游旅行": "#6C7BFF",
            "工资收入": "#0E8BD8"
        ]
        var changed = false

        do {
            let categories = try context.fetch(FetchDescriptor<Category>())
            for category in categories where isGreenHex(category.colorHex) {
                category.colorHex = categoryNames[category.name]
                    ?? fallbackColorHex(for: category.name)
                changed = true
            }

            let accounts = try context.fetch(FetchDescriptor<Account>())
            for account in accounts where isGreenHex(account.colorHex) {
                switch account.type {
                case .wechat: account.colorHex = "#25C8ED"
                case .investment: account.colorHex = "#2A57D6"
                default: account.colorHex = fallbackColorHex(for: account.name)
                }
                changed = true
            }
        } catch {
            return
        }

        if changed {
            try? context.save()
        }
    }

    private static let nonGreenFallbackColors = [
        "#4F6BFF", "#5AC8FA", "#6C7BFF", "#FF8F6B", "#9A70FF", "#8A97A8"
    ]

    private static func fallbackColorHex(for key: String) -> String {
        var accumulator = 0
        for scalar in key.unicodeScalars {
            accumulator = (accumulator &* 31 &+ Int(scalar.value)) & 0x7FFF_FFFF
        }
        return nonGreenFallbackColors[accumulator % nonGreenFallbackColors.count]
    }

    private static func isGreenHex(_ raw: String) -> Bool {
        let cleaned = raw.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else { return false }

        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        let maximum = max(red, green, blue)
        let minimum = min(red, green, blue)
        let delta = maximum - minimum
        guard delta > 0.035 else { return false }

        var hue: Double
        if maximum == red {
            hue = (green - blue) / delta
        } else if maximum == green {
            hue = 2 + (blue - red) / delta
        } else {
            hue = 4 + (red - green) / delta
        }
        hue *= 60
        if hue < 0 { hue += 360 }
        return hue >= 65 && hue <= 178
    }

    // MARK: Date helpers

    private static func currentMonthDate(
        day: Int,
        hour: Int,
        minute: Int,
        now: Date,
        calendar: Calendar
    ) -> Date {
        let today = calendar.component(.day, from: now)
        let clampedDay = min(max(day, 1), max(today, 1))
        let candidate = date(
            inMonthOffset: 0,
            day: clampedDay,
            hour: hour,
            minute: minute,
            now: now,
            calendar: calendar
        )
        return min(candidate, now)
    }

    private static func previousMonthDate(
        day: Int,
        hour: Int,
        minute: Int,
        now: Date,
        calendar: Calendar
    ) -> Date {
        date(
            inMonthOffset: -1,
            day: day,
            hour: hour,
            minute: minute,
            now: now,
            calendar: calendar
        )
    }

    private static func date(
        inMonthOffset offset: Int,
        day: Int,
        hour: Int,
        minute: Int,
        now: Date,
        calendar: Calendar
    ) -> Date {
        var monthComponents = calendar.dateComponents([.year, .month], from: now)
        monthComponents.day = 1
        let monthStart = calendar.date(from: monthComponents) ?? now
        let shiftedMonth = calendar.date(byAdding: .month, value: offset, to: monthStart) ?? monthStart
        let shiftedComponents = calendar.dateComponents([.year, .month], from: shiftedMonth)
        let daysInMonth = calendar.range(of: .day, in: .month, for: shiftedMonth)?.count ?? 28

        var target = shiftedComponents
        target.day = min(max(day, 1), daysInMonth)
        target.hour = hour
        target.minute = minute
        target.second = 0
        target.nanosecond = 0
        return calendar.date(from: target) ?? now
    }
}
