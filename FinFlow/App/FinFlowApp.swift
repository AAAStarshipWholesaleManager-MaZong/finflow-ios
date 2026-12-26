import SwiftData
import SwiftUI

@main
struct FinFlowApp: App {
    private let container: ModelContainer
    @AppStorage(FinFlowLanguage.storageKey) private var languageRaw = FinFlowLanguage.defaultLanguage.rawValue
    @AppStorage(FinFlowRegion.storageKey) private var regionCode = ""

    init() {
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

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.locale, resolvedLocale)
                .tint(FinFlowColor.brandInk)
        }
        .modelContainer(container)
    }
}
