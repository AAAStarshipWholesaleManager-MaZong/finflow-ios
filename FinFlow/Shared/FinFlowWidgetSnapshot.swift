import Foundation

/// Small, read-only summary shared with the WidgetKit extension through the
/// app group. It is written by the app whenever the ledger changes and never
/// writes back to SwiftData.
struct FinFlowWidgetSnapshot: Codable, Equatable {
    var totalBalance: Decimal
    var monthIncome: Decimal
    var monthExpense: Decimal
    var monthNet: Decimal
    var accountCount: Int
    var hasAccounts: Bool
    var overallBudgetLimit: Decimal?
    var overallBudgetSpent: Decimal?
    var updatedAt: Date
    var currencyCode: String

    static let placeholder = FinFlowWidgetSnapshot(
        totalBalance: Decimal(28_560),
        monthIncome: Decimal(8_500),
        monthExpense: Decimal(3_240),
        monthNet: Decimal(5_260),
        accountCount: 4,
        hasAccounts: true,
        overallBudgetLimit: Decimal(3_800),
        overallBudgetSpent: Decimal(3_240),
        updatedAt: .now,
        currencyCode: "CNY"
    )
}

enum FinFlowWidgetStore {
    static let appGroupID = "group.com.finflow.shared"
    static let snapshotKey = "finflow.widget.snapshot.v1"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    static func load() -> FinFlowWidgetSnapshot? {
        guard let data = defaults?.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(FinFlowWidgetSnapshot.self, from: data)
    }

    static func save(_ snapshot: FinFlowWidgetSnapshot) {
        guard let defaults, let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
    }
}
