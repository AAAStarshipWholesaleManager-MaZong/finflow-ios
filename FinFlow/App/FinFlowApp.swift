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
        _session = State(initialValue: FinFlowSession())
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
        SavingsGoal.self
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
