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
        let schema = Schema([
            Account.self,
            Category.self,
            Transaction.self,
            Transfer.self,
            UserProfile.self,
            Budget.self,
            SavingsGoal.self
        ])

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
