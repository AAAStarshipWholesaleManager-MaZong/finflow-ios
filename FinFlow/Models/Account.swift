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

    // Additive, optional metadata keeps existing local stores migratable.
    // Only the last four digits are ever stored; full card numbers, CVV and
    // banking credentials are deliberately not part of the model.
    var lastFourDigits: String?
    var currencyCode: String?
    var connectionStatusRaw: String?
    var providerName: String?
    var lastSyncedAt: Date?
    var lastBalance: Decimal?
    var dataFreshnessRaw: String?
    var creditLimit: Decimal?
    var isHidden: Bool?
    var isDefaultAccount: Bool?
    var sortOrder: Int?
    // Card package metadata. All optional so existing stores migrate in place.
    var cardIssuerID: String?
    var customIssuerName: String?
    var cardNetworkRaw: String?
    var cardThemeID: String?
    var cardArtworkData: Data?
    /// Whether pasted / Shortcut payment messages may record to this account.
    /// nil keeps the default (enabled) for accounts created before the feature.
    var autoRecordEnabled: Bool?
    /// Bank / institution name used for SMS template selection and tail
    /// mapping. Optional for older accounts.
    var bankName: String?
    /// Last time the user reconciled this account with a real balance.
    var lastCalibratedAt: Date?
    /// Provenance of the account's data (manual, bank SMS, bill import …).
    var dataSourceRaw: String?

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
        createdAt: Date = .now,
        lastFourDigits: String? = nil,
        currencyCode: String? = nil,
        connectionStatus: FinancialConnectionStatus = .manual,
        providerName: String? = nil,
        lastSyncedAt: Date? = nil,
        lastBalance: Decimal? = nil,
        dataFreshness: FinancialDataFreshness = .manual,
        creditLimit: Decimal? = nil,
        isHidden: Bool = false,
        isDefaultAccount: Bool = false,
        sortOrder: Int = 0,
        cardIssuerID: String? = nil,
        customIssuerName: String? = nil,
        cardNetworkRaw: String? = nil,
        cardThemeID: String? = nil,
        cardArtworkData: Data? = nil,
        autoRecordEnabled: Bool? = nil,
        bankName: String? = nil,
        lastCalibratedAt: Date? = nil,
        dataSourceRaw: String? = nil
    ) {
        self.id = id
        self.name = name
        self.typeRaw = type.rawValue
        self.initialBalance = initialBalance
        self.icon = icon
        self.colorHex = colorHex
        self.note = note
        self.createdAt = createdAt
        self.lastFourDigits = lastFourDigits
        self.currencyCode = currencyCode
        self.connectionStatusRaw = connectionStatus.rawValue
        self.providerName = providerName
        self.lastSyncedAt = lastSyncedAt
        self.lastBalance = lastBalance
        self.dataFreshnessRaw = dataFreshness.rawValue
        self.creditLimit = creditLimit
        self.isHidden = isHidden
        self.isDefaultAccount = isDefaultAccount
        self.sortOrder = sortOrder
        self.cardIssuerID = cardIssuerID
        self.customIssuerName = customIssuerName
        self.cardNetworkRaw = cardNetworkRaw
        self.cardThemeID = cardThemeID
        self.cardArtworkData = cardArtworkData
        self.autoRecordEnabled = autoRecordEnabled
        self.bankName = bankName
        self.lastCalibratedAt = lastCalibratedAt
        self.dataSourceRaw = dataSourceRaw
    }

    var dataSource: FinFlowAccountDataSource {
        get { dataSourceRaw.flatMap(FinFlowAccountDataSource.init(rawValue:)) ?? .manual }
        set { dataSourceRaw = newValue.rawValue }
    }

    /// Display name for the bank / wallet used by card-tail routing.
    var routingBankName: String {
        let bank = (bankName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !bank.isEmpty { return bank }
        let custom = (customIssuerName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        return name
    }

    var type: AccountType {
        get { AccountType(rawValue: typeRaw) ?? .custom }
        set { typeRaw = newValue.rawValue }
    }

    var displayCurrencyCode: String {
        let value = (currencyCode ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "CNY" : value.uppercased()
    }

    var displayAlias: String {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? type.title : trimmed
    }

    /// Last four digits only when the user actually recorded them. Manual
    /// accounts without a tail show nothing rather than a decorative mask.
    var maskedTail: String {
        let digits = (lastFourDigits ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !digits.isEmpty else { return "" }
        return "•••• \(digits.suffix(4))"
    }

    var connectionStatus: FinancialConnectionStatus {
        get { FinancialConnectionStatus(rawValue: connectionStatusRaw ?? "") ?? .manual }
        set { connectionStatusRaw = newValue.rawValue }
    }

    var dataFreshness: FinancialDataFreshness {
        get {
            guard let raw = dataFreshnessRaw else {
                return connectionStatus == .manual ? .manual : .unknown
            }
            return FinancialDataFreshness(rawValue: raw) ?? .unknown
        }
        set { dataFreshnessRaw = newValue.rawValue }
    }

    var providerDisplayName: String {
        let trimmed = (providerName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Manual" : trimmed
    }

    /// Credit cards are liabilities: a negative derived balance is outstanding
    /// debt. They never contribute a positive amount to total assets.
    var isCreditCard: Bool { type == .creditCard }
}
