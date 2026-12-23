import Foundation
import SwiftData

/// A recurring monthly budget. A `nil` category is the overall monthly budget;
/// a category budget limits spending in that category. Budgets start at
/// `startMonth` and remain active for every later month until replaced or
/// deleted, which keeps history meaningful without duplicating rows each month.
@Model
final class Budget {
    @Attribute(.unique) var id: UUID
    var amount: Decimal
    var startMonth: Date
    var createdAt: Date
    var category: Category?

    init(
        id: UUID = UUID(),
        amount: Decimal,
        startMonth: Date,
        category: Category? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.amount = amount
        self.startMonth = startMonth
        self.category = category
        self.createdAt = createdAt
    }
}
