import Foundation
import SwiftData

// MARK: - Enumerations

enum FinFlowTransactionSource: String, Codable, CaseIterable, Equatable {
    case manual
    case shortcutText = "shortcut_text"
    case bankSMS = "bank_sms"
    case wechatBill = "wechat_bill"
    case alipayBill = "alipay_bill"
    case orderScreenshot = "order_screenshot"
    case balanceAdjustment = "balance_adjustment"

    var title: String {
        switch self {
        case .manual: "手动记录"
        case .shortcutText: "快捷指令"
        case .bankSMS: "短信自动化"
        case .wechatBill: "微信账单"
        case .alipayBill: "支付宝账单"
        case .orderScreenshot: "截图记账"
        case .balanceAdjustment: "余额校准"
        }
    }
}

enum FinFlowTransactionStatus: String, Codable, CaseIterable, Equatable {
    case confirmed
    case pending
    case ignored

    var title: String {
        switch self {
        case .confirmed: "已入账"
        case .pending: "待确认"
        case .ignored: "已忽略"
        }
    }
}

enum FinFlowImportSource: String, Codable, CaseIterable, Equatable {
    case wechatBill = "wechat_bill"
    case alipayBill = "alipay_bill"
    case bankSMS = "bank_sms"
    case orderScreenshot = "order_screenshot"

    var title: String {
        switch self {
        case .wechatBill: "微信账单"
        case .alipayBill: "支付宝账单"
        case .bankSMS: "银行卡短信"
        case .orderScreenshot: "订单截图"
        }
    }

    var transactionSource: FinFlowTransactionSource {
        switch self {
        case .wechatBill: .wechatBill
        case .alipayBill: .alipayBill
        case .bankSMS: .bankSMS
        case .orderScreenshot: .orderScreenshot
        }
    }
}

enum FinFlowAccountDataSource: String, Codable, CaseIterable, Equatable {
    case manual
    case bankSMS = "bank_sms"
    case wechatBill = "wechat_bill"
    case alipayBill = "alipay_bill"
    case orderScreenshot = "order_screenshot"
    case mixed

    var title: String {
        switch self {
        case .manual: "手动维护"
        case .bankSMS: "短信自动化"
        case .wechatBill: "微信账单导入"
        case .alipayBill: "支付宝账单导入"
        case .orderScreenshot: "截图记账"
        case .mixed: "多种来源"
        }
    }
}

enum PendingReason: String, Codable, CaseIterable, Equatable {
    case missingTail = "missing_tail"
    case unknownTail = "unknown_tail"
    case accountNotFound = "account_not_found"
    case amountNotRecognized = "amount_not_recognized"
    case parseFailed = "parse_failed"
    case duplicateSuspected = "duplicate_suspected"

    var title: String {
        switch self {
        case .missingTail: "短信没有卡号尾号"
        case .unknownTail: "尾号没有绑定账户"
        case .accountNotFound: "找不到对应账户"
        case .amountNotRecognized: "没有识别到金额"
        case .parseFailed: "解析失败"
        case .duplicateSuspected: "疑似重复"
        }
    }
}

enum PendingStatus: String, Codable, CaseIterable, Equatable {
    case pending
    case confirmed
    case ignored

    var title: String {
        switch self {
        case .pending: "待确认"
        case .confirmed: "已确认"
        case .ignored: "已忽略"
        }
    }
}

// MARK: - Card tail mapping

/// Binds a bank card's last four digits (and optionally the SMS sender) to an
/// account. A bank with several cards has one mapping per card, so SMS can be
/// routed precisely; `mergeToMainAccount` lets a secondary card post into the
/// same aggregate account instead of opening its own balance bucket.
@Model
final class CardTailMapping {
    @Attribute(.unique) var id: UUID
    var bankName: String
    var tailNumber: String
    var accountID: UUID
    var cardType: String?
    var smsSender: String?
    var mergeToMainAccount: Bool
    var createdAt: Date

    init(
        id: UUID = UUID(),
        bankName: String,
        tailNumber: String,
        accountID: UUID,
        cardType: String? = nil,
        smsSender: String? = nil,
        mergeToMainAccount: Bool = false,
        createdAt: Date = .now
    ) {
        self.id = id
        self.bankName = bankName
        self.tailNumber = tailNumber
        self.accountID = accountID
        self.cardType = cardType
        self.smsSender = smsSender
        self.mergeToMainAccount = mergeToMainAccount
        self.createdAt = createdAt
    }
}

// MARK: - Import batch

/// One import operation (CSV bill or other parsed file). The raw file is never
/// kept by the app: parsing reads the file the user picked and records only its
/// hash and counts, so `rawFileDeleted` is true from the moment the batch is
/// written.
@Model
final class ImportBatch {
    @Attribute(.unique) var id: UUID
    var sourceTypeRaw: String
    var fileHash: String
    var parserVersion: String
    var importedAt: Date
    var newCount: Int
    var duplicateCount: Int
    var failedCount: Int
    var rawFileDeleted: Bool
    var fileName: String?
    var accountID: UUID?
    var reverted: Bool?

    init(
        id: UUID = UUID(),
        source: FinFlowImportSource,
        fileHash: String,
        parserVersion: String,
        importedAt: Date = .now,
        newCount: Int,
        duplicateCount: Int,
        failedCount: Int,
        rawFileDeleted: Bool = true,
        fileName: String? = nil,
        accountID: UUID? = nil,
        reverted: Bool? = nil
    ) {
        self.id = id
        self.sourceTypeRaw = source.rawValue
        self.fileHash = fileHash
        self.parserVersion = parserVersion
        self.importedAt = importedAt
        self.newCount = newCount
        self.duplicateCount = duplicateCount
        self.failedCount = failedCount
        self.rawFileDeleted = rawFileDeleted
        self.fileName = fileName
        self.accountID = accountID
        self.reverted = reverted
    }

    var source: FinFlowImportSource {
        FinFlowImportSource(rawValue: sourceTypeRaw) ?? .bankSMS
    }
}

// MARK: - Pending queue

@Model
final class PendingItem {
    @Attribute(.unique) var id: UUID
    var sourceTypeRaw: String
    var rawTextRedacted: String
    var parsedAmount: Decimal?
    var parsedTime: Date?
    var parsedTail: String?
    var parsedMerchant: String?
    var parsedDirectionRaw: String?
    var parsedPaymentMethod: String?
    var reasonRaw: String
    var statusRaw: String
    var imageHash: String?
    var ocrTextRedacted: String?
    var createdAt: Date
    var resolvedTransactionID: UUID?

    init(
        id: UUID = UUID(),
        source: FinFlowImportSource,
        rawTextRedacted: String,
        parsedAmount: Decimal? = nil,
        parsedTime: Date? = nil,
        parsedTail: String? = nil,
        parsedMerchant: String? = nil,
        parsedDirection: TransactionKind? = nil,
        parsedPaymentMethod: String? = nil,
        reason: PendingReason,
        status: PendingStatus = .pending,
        imageHash: String? = nil,
        ocrTextRedacted: String? = nil,
        createdAt: Date = .now,
        resolvedTransactionID: UUID? = nil
    ) {
        self.id = id
        self.sourceTypeRaw = source.rawValue
        self.rawTextRedacted = rawTextRedacted
        self.parsedAmount = parsedAmount
        self.parsedTime = parsedTime
        self.parsedTail = parsedTail
        self.parsedMerchant = parsedMerchant
        self.parsedDirectionRaw = parsedDirection?.rawValue
        self.parsedPaymentMethod = parsedPaymentMethod
        self.reasonRaw = reason.rawValue
        self.statusRaw = status.rawValue
        self.imageHash = imageHash
        self.ocrTextRedacted = ocrTextRedacted
        self.createdAt = createdAt
        self.resolvedTransactionID = resolvedTransactionID
    }

    var source: FinFlowImportSource {
        FinFlowImportSource(rawValue: sourceTypeRaw) ?? .bankSMS
    }

    var reason: PendingReason {
        PendingReason(rawValue: reasonRaw) ?? .parseFailed
    }

    var status: PendingStatus {
        get { PendingStatus(rawValue: statusRaw) ?? .pending }
        set { statusRaw = newValue.rawValue }
    }

    var parsedDirection: TransactionKind? {
        get { parsedDirectionRaw.flatMap(TransactionKind.init(rawValue:)) }
        set { parsedDirectionRaw = newValue?.rawValue }
    }
}

// MARK: - Balance adjustment

@Model
final class BalanceAdjustment {
    @Attribute(.unique) var id: UUID
    var accountID: UUID
    var expectedBalance: Decimal
    var actualBalance: Decimal
    var difference: Decimal
    var createdAt: Date
    var transactionID: UUID?

    init(
        id: UUID = UUID(),
        accountID: UUID,
        expectedBalance: Decimal,
        actualBalance: Decimal,
        difference: Decimal,
        createdAt: Date = .now,
        transactionID: UUID? = nil
    ) {
        self.id = id
        self.accountID = accountID
        self.expectedBalance = expectedBalance
        self.actualBalance = actualBalance
        self.difference = difference
        self.createdAt = createdAt
        self.transactionID = transactionID
    }
}

// MARK: - Parser template

/// Versioned SMS template. `regexRules` is a JSON array of rule objects; the
/// built-in defaults are seeded into every account store and can be inspected
/// or disabled, while parser updates ship a higher `version`.
@Model
final class ParserTemplate {
    @Attribute(.unique) var id: UUID
    var bankName: String
    var version: Int
    var regexRules: String
    var enabled: Bool
    var builtIn: Bool?
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        bankName: String,
        version: Int,
        regexRules: String,
        enabled: Bool = true,
        builtIn: Bool = true,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.bankName = bankName
        self.version = version
        self.regexRules = regexRules
        self.enabled = enabled
        self.builtIn = builtIn
        self.updatedAt = updatedAt
    }
}

// MARK: - Screenshot parse record

@Model
final class ScreenshotParseRecord {
    @Attribute(.unique) var id: UUID
    var imageHash: String
    var ocrTextRedacted: String
    var parsedAmount: Decimal?
    var parsedMerchant: String?
    var parsedTime: Date?
    var sourceApp: String?
    var statusRaw: String
    var isDuplicate: Bool
    var createdAt: Date
    var pendingItemID: UUID?

    init(
        id: UUID = UUID(),
        imageHash: String,
        ocrTextRedacted: String,
        parsedAmount: Decimal? = nil,
        parsedMerchant: String? = nil,
        parsedTime: Date? = nil,
        sourceApp: String? = nil,
        status: PendingStatus = .pending,
        isDuplicate: Bool = false,
        createdAt: Date = .now,
        pendingItemID: UUID? = nil
    ) {
        self.id = id
        self.imageHash = imageHash
        self.ocrTextRedacted = ocrTextRedacted
        self.parsedAmount = parsedAmount
        self.parsedMerchant = parsedMerchant
        self.parsedTime = parsedTime
        self.sourceApp = sourceApp
        self.statusRaw = status.rawValue
        self.isDuplicate = isDuplicate
        self.createdAt = createdAt
        self.pendingItemID = pendingItemID
    }

    var status: PendingStatus {
        get { PendingStatus(rawValue: statusRaw) ?? .pending }
        set { statusRaw = newValue.rawValue }
    }
}
