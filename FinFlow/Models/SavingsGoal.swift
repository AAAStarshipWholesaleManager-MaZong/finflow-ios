import Foundation
import SwiftData

/// A manual savings target. `savedAmount` is updated by the user and does not
/// move money between accounts; it is a planning record rather than a transfer.
@Model
final class SavingsGoal {
    @Attribute(.unique) var id: UUID
    var name: String
    var targetAmount: Decimal
    var savedAmount: Decimal
    var targetDate: Date?
    var icon: String
    var note: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        targetAmount: Decimal,
        savedAmount: Decimal = .zero,
        targetDate: Date? = nil,
        icon: String = "target",
        note: String = "",
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.targetAmount = targetAmount
        self.savedAmount = savedAmount
        self.targetDate = targetDate
        self.icon = icon
        self.note = note
        self.createdAt = createdAt
    }
}
