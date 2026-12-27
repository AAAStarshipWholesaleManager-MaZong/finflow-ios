import Foundation
import SwiftData

@Model
final class Transaction {
    @Attribute(.unique) var id: UUID
    /// Always stored as a positive magnitude. `kind` determines the direction.
    var amount: Decimal
    var kindRaw: String
    var date: Date
    var note: String
    var tags: [String]
    @Attribute(.externalStorage) var attachmentData: Data?
    var createdAt: Date

    // Provenance metadata for imported / automated entries. All optional so
    // existing local stores migrate in place.
    var sourceRaw: String?
    var externalTransactionId: String?
    var importBatchId: UUID?
    var statusRaw: String?
    var rawReference: String?

    var account: Account?
    var category: Category?

    init(
        id: UUID = UUID(),
        amount: Decimal,
        kind: TransactionKind,
        date: Date = .now,
        note: String = "",
        tags: [String] = [],
        attachmentData: Data? = nil,
        account: Account? = nil,
        category: Category? = nil,
        createdAt: Date = .now,
        source: FinFlowTransactionSource? = nil,
        externalTransactionId: String? = nil,
        importBatchId: UUID? = nil,
        status: FinFlowTransactionStatus? = nil,
        rawReference: String? = nil
    ) {
        self.id = id
        self.amount = amount
        self.kindRaw = kind.rawValue
        self.date = date
        self.note = note
        self.tags = tags
        self.attachmentData = attachmentData
        self.account = account
        self.category = category
        self.createdAt = createdAt
        self.sourceRaw = source?.rawValue
        self.externalTransactionId = externalTransactionId
        self.importBatchId = importBatchId
        self.statusRaw = status?.rawValue
        self.rawReference = rawReference
    }

    var source: FinFlowTransactionSource {
        get { sourceRaw.flatMap(FinFlowTransactionSource.init(rawValue:)) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }

    var status: FinFlowTransactionStatus {
        get { statusRaw.flatMap(FinFlowTransactionStatus.init(rawValue:)) ?? .confirmed }
        set { statusRaw = newValue.rawValue }
    }

    var kind: TransactionKind {
        get { TransactionKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    var displayTitle: String {
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNote.isEmpty { return trimmedNote }
        return category?.name ?? "未分类"
    }
}
