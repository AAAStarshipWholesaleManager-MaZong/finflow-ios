import Foundation
import SwiftData

/// A versioned, human-readable local backup. This build exports the ledger for
/// safe keeping; import/restore is intentionally not wired until it can be
/// validated against every model relationship and duplicate ID case.
struct LedgerExportSnapshot: Codable {
    let schemaVersion: Int
    let exportedAt: Date
    let profile: ProfileDTO?
    let accounts: [AccountDTO]
    let categories: [CategoryDTO]
    let transactions: [TransactionDTO]
    let transfers: [TransferDTO]
    let budgets: [BudgetDTO]
    let savingsGoals: [SavingsGoalDTO]
}

struct ProfileDTO: Codable {
    let id: UUID
    let displayName: String
    let currencyCode: String
    let createdAt: Date
}

struct AccountDTO: Codable {
    let id: UUID
    let name: String
    let typeRaw: String
    let initialBalance: Decimal
    let icon: String
    let colorHex: String
    let note: String
    let createdAt: Date
    let lastFourDigits: String?
    let currencyCode: String?
    let connectionStatusRaw: String?
    let providerName: String?
    let lastSyncedAt: Date?
    let lastBalance: Decimal?
    let dataFreshnessRaw: String?
    let creditLimit: Decimal?
    let isHidden: Bool?
    let isDefaultAccount: Bool?
    let sortOrder: Int?
}

struct CategoryDTO: Codable {
    let id: UUID
    let name: String
    let kindRaw: String
    let icon: String
    let colorHex: String
    let isDefault: Bool
    let sortOrder: Int
    let createdAt: Date
}

struct TransactionDTO: Codable {
    let id: UUID
    let amount: Decimal
    let kindRaw: String
    let date: Date
    let note: String
    let tags: [String]
    let createdAt: Date
    let accountID: UUID?
    let categoryID: UUID?
    let attachmentData: Data?
}

struct TransferDTO: Codable {
    let id: UUID
    let amount: Decimal
    let date: Date
    let note: String
    let createdAt: Date
    let fromAccountID: UUID?
    let toAccountID: UUID?
}

struct BudgetDTO: Codable {
    let id: UUID
    let amount: Decimal
    let startMonth: Date
    let createdAt: Date
    let categoryID: UUID?
}

struct SavingsGoalDTO: Codable {
    let id: UUID
    let name: String
    let targetAmount: Decimal
    let savedAmount: Decimal
    let targetDate: Date?
    let icon: String
    let note: String
    let createdAt: Date
}

@MainActor
enum LedgerExportService {
    static func exportData(context: ModelContext) throws -> Data {
        let accounts = try context.fetch(FetchDescriptor<Account>())
        let categories = try context.fetch(FetchDescriptor<Category>())
        let transactions = try context.fetch(FetchDescriptor<Transaction>())
        let transfers = try context.fetch(FetchDescriptor<Transfer>())
        let budgets = try context.fetch(FetchDescriptor<Budget>())
        let goals = try context.fetch(FetchDescriptor<SavingsGoal>())
        let profile = try context.fetch(FetchDescriptor<UserProfile>()).first

        let snapshot = LedgerExportSnapshot(
            schemaVersion: 1,
            exportedAt: .now,
            profile: profile.map {
                ProfileDTO(
                    id: $0.id,
                    displayName: $0.displayName,
                    currencyCode: $0.currencyCode,
                    createdAt: $0.createdAt
                )
            },
            accounts: accounts.map {
                AccountDTO(
                    id: $0.id,
                    name: $0.name,
                    typeRaw: $0.typeRaw,
                    initialBalance: $0.initialBalance,
                    icon: $0.icon,
                    colorHex: $0.colorHex,
                    note: $0.note,
                    createdAt: $0.createdAt,
                    lastFourDigits: $0.lastFourDigits,
                    currencyCode: $0.currencyCode,
                    connectionStatusRaw: $0.connectionStatusRaw,
                    providerName: $0.providerName,
                    lastSyncedAt: $0.lastSyncedAt,
                    lastBalance: $0.lastBalance,
                    dataFreshnessRaw: $0.dataFreshnessRaw,
                    creditLimit: $0.creditLimit,
                    isHidden: $0.isHidden,
                    isDefaultAccount: $0.isDefaultAccount,
                    sortOrder: $0.sortOrder
                )
            },
            categories: categories.map {
                CategoryDTO(
                    id: $0.id,
                    name: $0.name,
                    kindRaw: $0.kindRaw,
                    icon: $0.icon,
                    colorHex: $0.colorHex,
                    isDefault: $0.isDefault,
                    sortOrder: $0.sortOrder,
                    createdAt: $0.createdAt
                )
            },
            transactions: transactions.map {
                TransactionDTO(
                    id: $0.id,
                    amount: $0.amount,
                    kindRaw: $0.kindRaw,
                    date: $0.date,
                    note: $0.note,
                    tags: $0.tags,
                    createdAt: $0.createdAt,
                    accountID: $0.account?.id,
                    categoryID: $0.category?.id,
                    attachmentData: $0.attachmentData
                )
            },
            transfers: transfers.map {
                TransferDTO(
                    id: $0.id,
                    amount: $0.amount,
                    date: $0.date,
                    note: $0.note,
                    createdAt: $0.createdAt,
                    fromAccountID: $0.fromAccount?.id,
                    toAccountID: $0.toAccount?.id
                )
            },
            budgets: budgets.map {
                BudgetDTO(
                    id: $0.id,
                    amount: $0.amount,
                    startMonth: $0.startMonth,
                    createdAt: $0.createdAt,
                    categoryID: $0.category?.id
                )
            },
            savingsGoals: goals.map {
                SavingsGoalDTO(
                    id: $0.id,
                    name: $0.name,
                    targetAmount: $0.targetAmount,
                    savedAmount: $0.savedAmount,
                    targetDate: $0.targetDate,
                    icon: $0.icon,
                    note: $0.note,
                    createdAt: $0.createdAt
                )
            }
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(snapshot)
    }

    static func writeTemporaryFile(context: ModelContext, now: Date = .now) throws -> URL {
        let data = try exportData(context: context)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("FinFlow-Backup-\(formatter.string(from: now)).json")
        try data.write(to: url, options: [.atomic])
        return url
    }
}
