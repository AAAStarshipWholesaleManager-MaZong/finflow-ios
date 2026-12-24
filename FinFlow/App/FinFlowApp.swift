import SwiftData
import SwiftUI

@main
struct FinFlowApp: App {
    private let container: ModelContainer
    @AppStorage("finflow.appearance") private var appearanceRaw = FinFlowAppearance.system.rawValue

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
        } catch {
            fatalError("FinFlow could not open its local data store.")
        }
        self.container = container
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .preferredColorScheme(FinFlowAppearance(rawValue: appearanceRaw)?.colorScheme)
                .tint(FinFlowColor.brandInk)
        }
        .modelContainer(container)
    }
}
