import Foundation
import SwiftData

/// A movement between two of the user's own accounts. It changes balances but is never
/// counted as income or expense.
@Model
final class Transfer {
    @Attribute(.unique) var id: UUID
    var amount: Decimal
    var date: Date
    var note: String
    var createdAt: Date

    var fromAccount: Account?
    var toAccount: Account?

    init(
        id: UUID = UUID(),
        amount: Decimal,
        date: Date = .now,
        note: String = "",
        fromAccount: Account? = nil,
        toAccount: Account? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.amount = amount
        self.date = date
        self.note = note
        self.fromAccount = fromAccount
        self.toAccount = toAccount
        self.createdAt = createdAt
    }

    var displayTitle: String {
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedNote.isEmpty ? "账户转账" : trimmedNote
    }
}
