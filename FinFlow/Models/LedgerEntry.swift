import Foundation

/// A read-only union used by feeds and detail screens. Transactions and transfers stay
/// separate entities in storage and are merged only for presentation.
enum LedgerEntry: Identifiable {
    case transaction(Transaction)
    case transfer(Transfer)

    var id: UUID {
        switch self {
        case .transaction(let transaction): transaction.id
        case .transfer(let transfer): transfer.id
        }
    }

    var date: Date {
        switch self {
        case .transaction(let transaction): transaction.date
        case .transfer(let transfer): transfer.date
        }
    }

    var createdAt: Date {
        switch self {
        case .transaction(let transaction): transaction.createdAt
        case .transfer(let transfer): transfer.createdAt
        }
    }

    var amount: Decimal {
        switch self {
        case .transaction(let transaction): transaction.amount
        case .transfer(let transfer): transfer.amount
        }
    }

    var kind: TransactionKind {
        switch self {
        case .transaction(let transaction): transaction.kind
        case .transfer: .transfer
        }
    }
}
