import SwiftData
import SwiftUI

@main
struct FinFlowApp: App {
    private let container: ModelContainer
    @State private var session: FinFlowSession
    @State private var biometric: FinFlowBiometricAuth
    @AppStorage(FinFlowLanguage.storageKey) private var languageRaw = FinFlowLanguage.defaultLanguage.rawValue
    @AppStorage(FinFlowRegion.storageKey) private var regionCode = ""

    init() {
        _session = State(initialValue: FinFlowRuntime.session)
        _biometric = State(initialValue: FinFlowBiometricAuth())
        let schema = FinFlowSchema.schema

        let container: ModelContainer
        do {
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(for: schema, configurations: [configuration])
            SeedData.seedIfNeeded(in: container.mainContext)
            SeedData.migrateGreenColors(in: container.mainContext)
        } catch {
            fatalError("FinFlow could not open its local data store.")
        }
        self.container = container
    }

    private var resolvedLocale: Locale {
        _ = languageRaw
        _ = regionCode
        return FinFlowLanguage.activeLocale
    }

    /// Unit-test bundles are hosted inside the app. Rendering the real login
    /// UI in that host can stall XCTest's runner handshake on CI simulators, so
    /// the host shows a neutral surface. UI-test launches opt back into the
    /// full app with FINFLOW_UI_TEST=1 and are not affected.
    private var isUnitTestHost: Bool {
        NSClassFromString("XCTestCase") != nil
            && ProcessInfo.processInfo.environment["FINFLOW_UI_TEST"] != "1"
    }

    var body: some Scene {
        WindowGroup {
            if isUnitTestHost {
                Color.clear
            } else {
                RootView()
                    .environment(session)
                    .environment(biometric)
                    .environment(\.locale, resolvedLocale)
                    .tint(FinFlowColor.brandInk)
            }
        }
        .modelContainer(container)
    }
}

// MARK: - Process-wide runtime

/// The single session instance shared by the app UI and App Intents, so a
/// Shortcut records into the same signed-in account store the UI is showing.
@MainActor
enum FinFlowRuntime {
    static let session = FinFlowSession()
}

// MARK: - Shared stores

/// The single SwiftData schema shared by the signed-in store and the
/// ephemeral guest store.
enum FinFlowSchema {
    static let schema = Schema([
        Account.self,
        Category.self,
        Transaction.self,
        Transfer.self,
        UserProfile.self,
        Budget.self,
        SavingsGoal.self,
        CardTailMapping.self,
        ImportBatch.self,
        PendingItem.self,
        BalanceAdjustment.self,
        ParserTemplate.self,
        ScreenshotParseRecord.self
    ])
}

/// Logged-out browsing uses a separate in-memory store. The real ledger is never
/// queried before authentication, so a guest sees the finished interface with
/// honest zero/empty data instead of another user's local records. Signing in
/// swaps the environment back to the persistent store at once.
@MainActor
enum FinFlowGuestStore {
    static let container: ModelContainer = {
        do {
            let configuration = ModelConfiguration(
                schema: FinFlowSchema.schema,
                isStoredInMemoryOnly: true
            )
            let container = try ModelContainer(
                for: FinFlowSchema.schema,
                configurations: [configuration]
            )
            container.mainContext.insert(UserProfile(displayName: "访客"))
            try? container.mainContext.save()
            return container
        } catch {
            fatalError("FinFlow could not open its guest store.")
        }
    }()

    /// Called before each guest session so leaving and re-entering guest mode
    /// always starts from clean, empty boxes.
    static func reset() {
        let context = container.mainContext
        do {
            for transaction in try context.fetch(FetchDescriptor<Transaction>()) {
                context.delete(transaction)
            }
            for transfer in try context.fetch(FetchDescriptor<Transfer>()) {
                context.delete(transfer)
            }
            for budget in try context.fetch(FetchDescriptor<Budget>()) {
                context.delete(budget)
            }
            for goal in try context.fetch(FetchDescriptor<SavingsGoal>()) {
                context.delete(goal)
            }
            for account in try context.fetch(FetchDescriptor<Account>()) {
                context.delete(account)
            }
            for category in try context.fetch(FetchDescriptor<Category>()) {
                context.delete(category)
            }
            for profile in try context.fetch(FetchDescriptor<UserProfile>()) {
                context.delete(profile)
            }
            context.insert(UserProfile(displayName: "访客"))
            try context.save()
        } catch {
            // An in-memory guest store cannot lose user data. A failed reset is
            // still empty on a cold launch, so continue with the current state.
        }
    }
}

// MARK: - Per-account stores

/// Email accounts never share the seed/demo ledger. Each account gets its own
/// SwiftData store under Application Support, so a brand-new account starts
/// empty and two accounts on the same phone cannot read each other's cards.
/// A one-time seed of default categories keeps the add-transaction UI useful
/// without creating any financial data.
@MainActor
enum FinFlowAccountStore {
    private struct CategorySeed {
        let name: String
        let icon: String
        let colorHex: String
        let isDefault: Bool
    }

    private static var containers: [String: ModelContainer] = [:]

    static func container(for accountID: String) -> ModelContainer {
        if let existing = containers[accountID] {
            return existing
        }

        let safeName = String(accountID.map { character -> Character in
            character.isLetter || character.isNumber || character == "-" || character == "_"
                ? character
                : "_"
        })
        let fileName = safeName.isEmpty ? "account" : safeName

        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let directory = base.appendingPathComponent("FinFlow/Accounts", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("\(fileName).store")

        do {
            let configuration = ModelConfiguration(
                "Account-\(fileName)",
                schema: FinFlowSchema.schema,
                url: url
            )
            let container = try ModelContainer(
                for: FinFlowSchema.schema,
                configurations: [configuration]
            )
            containers[accountID] = container
            return container
        } catch {
            fatalError("FinFlow could not open the account store.")
        }
    }

    /// Called before the signed-in UI appears. It creates the profile and
    /// default categories in a new account store, and only on that very first
    /// preparation copies the account's own summary (never the main demo store)
    /// into the local store.
    static func prepare(account: AccountSession, remoteLedger: FinFlowLedgerSnapshot?) {
        let container = container(for: account.accountID)
        let context = container.mainContext

        let profiles = (try? context.fetch(
            FetchDescriptor<UserProfile>(sortBy: [SortDescriptor(\.createdAt)])
        )) ?? []
        let hadProfile = !profiles.isEmpty

        let cleanName = account.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = cleanName.isEmpty ? "朋友" : cleanName
        if let profile = profiles.first {
            if profile.displayName != displayName {
                profile.displayName = displayName
                try? context.save()
            }
        } else {
            context.insert(
                UserProfile(
                    displayName: displayName,
                    currencyCode: remoteLedger?.currency ?? "CNY"
                )
            )
            try? context.save()
        }

        seedCategoriesIfNeeded(in: context)
        FinFlowParserTemplateDefaults.seedTemplatesIfNeeded(in: context)

        if !hadProfile, let remoteLedger {
            hydrate(remoteLedger, in: context)
        }
    }

    private static func seedCategoriesIfNeeded(in context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<Category>())) ?? 0
        guard existing == 0 else { return }

        let now = Date()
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
        let incomeSeeds: [CategorySeed] = [
            .init(name: "工资收入", icon: "banknote.fill", colorHex: "#0E8BD8", isDefault: true),
            .init(name: "奖金补贴", icon: "rosette", colorHex: "#FFAD42", isDefault: false),
            .init(name: "兼职收入", icon: "briefcase.fill", colorHex: "#3478F6", isDefault: false),
            .init(name: "投资收益", icon: "chart.line.uptrend.xyaxis", colorHex: "#25C8ED", isDefault: false),
            .init(name: "生活费", icon: "wallet.pass.fill", colorHex: "#9A70FF", isDefault: false),
            .init(name: "转账收入", icon: "arrow.left.arrow.right.circle.fill", colorHex: "#2A57D6", isDefault: false),
            .init(name: "其他收入", icon: "plus.circle.fill", colorHex: "#8A97A8", isDefault: false)
        ]

        for (index, seed) in expenseSeeds.enumerated() {
            context.insert(
                Category(
                    name: seed.name,
                    kind: .expense,
                    icon: seed.icon,
                    colorHex: seed.colorHex,
                    isDefault: seed.isDefault,
                    sortOrder: index,
                    createdAt: now.addingTimeInterval(Double(index) * 0.001)
                )
            )
        }
        for (index, seed) in incomeSeeds.enumerated() {
            context.insert(
                Category(
                    name: seed.name,
                    kind: .income,
                    icon: seed.icon,
                    colorHex: seed.colorHex,
                    isDefault: seed.isDefault,
                    sortOrder: index,
                    createdAt: now.addingTimeInterval(Double(index) * 0.001)
                )
            )
        }
        try? context.save()
    }

    private static func hydrate(_ snapshot: FinFlowLedgerSnapshot, in context: ModelContext) {
        let formatter = Locale(identifier: "en_US_POSIX")
        for item in snapshot.accounts {
            let account = Account(
                id: UUID(uuidString: item.id) ?? UUID(),
                name: item.name,
                type: AccountType(rawValue: item.type) ?? .custom,
                // The metadata summary stores the current balance, not full
                // transaction rows. Start from that balance so the wallet and
                // dashboard agree with the account service without inventing
                // synthetic transactions.
                initialBalance: Decimal(string: item.balance, locale: formatter)
                    ?? Decimal(string: item.initialBalance, locale: formatter)
                    ?? .zero,
                icon: item.icon,
                colorHex: item.colorHex,
                note: item.note,
                createdAt: FinFlowISO8601.date(from: item.createdAt) ?? .now,
                lastFourDigits: item.lastFour,
                currencyCode: item.currency,
                connectionStatus: .manual,
                providerName: "FinFlow",
                lastSyncedAt: .now,
                lastBalance: nil,
                dataFreshness: .manual,
                creditLimit: item.creditLimit.flatMap { Decimal(string: $0, locale: formatter) },
                isHidden: item.isHidden,
                isDefaultAccount: item.isDefault,
                sortOrder: item.sortOrder,
                cardIssuerID: item.issuerId,
                customIssuerName: item.customIssuerName,
                cardNetworkRaw: item.network,
                cardThemeID: item.themeId,
                cardArtworkData: nil
            )
            context.insert(account)
        }
        try? context.save()
    }
}
