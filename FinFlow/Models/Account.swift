import Foundation
import SwiftData

@Model
final class Account {
    @Attribute(.unique) var id: UUID
    var name: String
    var typeRaw: String
    /// Opening balance before the first recorded transaction. Credit cards use a negative
    /// opening balance to represent outstanding debt.
    var initialBalance: Decimal
    var icon: String
    var colorHex: String
    var note: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \Transaction.account)
    var transactions: [Transaction] = []

    @Relationship(deleteRule: .cascade, inverse: \Transfer.fromAccount)
    var outgoingTransfers: [Transfer] = []

    @Relationship(deleteRule: .cascade, inverse: \Transfer.toAccount)
    var incomingTransfers: [Transfer] = []

    init(
        id: UUID = UUID(),
        name: String,
        type: AccountType,
        initialBalance: Decimal,
        icon: String,
        colorHex: String,
        note: String = "",
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.typeRaw = type.rawValue
        self.initialBalance = initialBalance
        self.icon = icon
        self.colorHex = colorHex
        self.note = note
        self.createdAt = createdAt
    }

    var type: AccountType {
        get { AccountType(rawValue: typeRaw) ?? .custom }
        set { typeRaw = newValue.rawValue }
    }
}
