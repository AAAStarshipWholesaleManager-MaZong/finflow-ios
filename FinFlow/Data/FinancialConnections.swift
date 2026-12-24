import Foundation
import SwiftData

// MARK: - Connection state

enum FinancialConnectionStatus: String, Codable, CaseIterable, Identifiable {
    case manual
    case connected
    case syncing
    case reauthorizationRequired = "reauthorization_required"
    case failed
    case unavailable

    var id: String { rawValue }

    var title: String {
        switch self {
        case .manual: "手动账户"
        case .connected: "已连接"
        case .syncing: "同步中"
        case .reauthorizationRequired: "需要重新授权"
        case .failed: "连接失败"
        case .unavailable: "暂不可用"
        }
    }

    var detail: String {
        switch self {
        case .manual: "余额由你手动维护，账单只保存在本机"
        case .connected: "数据由已授权的连接服务提供"
        case .syncing: "正在获取最新余额"
        case .reauthorizationRequired: "授权已过期，需要重新授权后才能继续同步"
        case .failed: "上次同步失败，可稍后重试或改用手动更新"
        case .unavailable: "当前市场或构建环境未启用该连接服务"
        }
    }

    var symbolName: String {
        switch self {
        case .manual: "hand.tap"
        case .connected: "checkmark.seal.fill"
        case .syncing: "arrow.triangle.2.circlepath"
        case .reauthorizationRequired: "person.badge.key.fill"
        case .failed: "exclamationmark.triangle.fill"
        case .unavailable: "slash.circle"
        }
    }

    var isConnected: Bool {
        self == .connected || self == .syncing
    }
}

enum FinancialDataFreshness: String, Codable, CaseIterable {
    case manual
    case fresh
    case stale
    case unknown

    var title: String {
        switch self {
        case .manual: "本地手动数据"
        case .fresh: "数据新鲜"
        case .stale: "数据可能已过期"
        case .unknown: "更新时间未知"
        }
    }
}

// MARK: - Provider abstraction

struct FinancialProviderDescriptor: Identifiable, Equatable {
    let id: String
    let name: String
    let summary: String
    let coverage: String
    let accountTypes: String
    let requirements: String
    let isAvailableInThisBuild: Bool
    let availabilityNote: String
}

struct FinancialSyncRequest {
    let accountID: UUID
    let currencyCode: String
    /// Derived local balance. Only the manual provider uses this value.
    let localBalance: Decimal
}

struct FinancialBalanceSnapshot: Equatable {
    let balance: Decimal
    let currencyCode: String
    let observedAt: Date
}

enum FinancialConnectionError: LocalizedError {
    case providerNotConfigured(String)
    case reauthorizationRequired
    case unavailable
    case network(String)

    var errorDescription: String? {
        switch self {
        case .providerNotConfigured(let name):
            "\(name) 尚未配置服务端凭证或授权，当前未连接。"
        case .reauthorizationRequired:
            "授权已过期，请重新授权后再同步。"
        case .unavailable:
            "该服务在当前地区或构建环境不可用。"
        case .network(let message):
            message
        }
    }
}

/// Providers are server-brokered or Apple-entitled adapters. The iOS client is
/// deliberately not given API secrets and never talks to a bank, Alipay or
/// WeChat login page directly. Only the manual provider is enabled in this build.
protocol FinancialConnectionProvider {
    var descriptor: FinancialProviderDescriptor { get }
    func fetchBalance(for request: FinancialSyncRequest) async throws -> FinancialBalanceSnapshot
}

protocol BankConnectionProvider: FinancialConnectionProvider {}
protocol WalletConnectionProvider: FinancialConnectionProvider {}

struct ManualAccountProvider: FinancialConnectionProvider {
    static let identifier = "manual.accounts"

    let descriptor = FinancialProviderDescriptor(
        id: ManualAccountProvider.identifier,
        name: "Manual",
        summary: "本地手动维护余额与账单",
        coverage: "全球通用",
        accountTypes: "现金、银行卡、数字钱包、投资、自定义账户",
        requirements: "无需金融授权",
        isAvailableInThisBuild: true,
        availabilityNote: "可用。余额来自本机账本，不代表银行实时余额。"
    )

    func fetchBalance(for request: FinancialSyncRequest) async throws -> FinancialBalanceSnapshot {
        FinancialBalanceSnapshot(
            balance: request.localBalance,
            currencyCode: request.currencyCode,
            observedAt: .now
        )
    }
}

/// An explicit, fail-closed adapter for a provider that is not wired in yet.
/// It never reports success or fabricates a balance.
struct UnconfiguredConnectionProvider: FinancialConnectionProvider {
    let descriptor: FinancialProviderDescriptor

    func fetchBalance(for request: FinancialSyncRequest) async throws -> FinancialBalanceSnapshot {
        throw FinancialConnectionError.providerNotConfigured(descriptor.name)
    }
}

struct UnavailableWalletProvider: WalletConnectionProvider {
    let descriptor: FinancialProviderDescriptor

    func fetchBalance(for request: FinancialSyncRequest) async throws -> FinancialBalanceSnapshot {
        throw FinancialConnectionError.unavailable
    }
}

struct UnavailableBankProvider: BankConnectionProvider {
    let descriptor: FinancialProviderDescriptor

    func fetchBalance(for request: FinancialSyncRequest) async throws -> FinancialBalanceSnapshot {
        throw FinancialConnectionError.unavailable
    }
}

enum FinancialProviderCatalog {
    static let manual = ManualAccountProvider()

    static let financeKit = FinancialProviderDescriptor(
        id: "apple.financekit",
        name: "Apple FinanceKit",
        summary: "Apple Wallet 中符合资格的账户数据",
        coverage: "美国：Apple Card、Apple Cash、Savings；英国：部分支持 Open Banking 的机构（如 Barclays、HSBC、Monzo 等）",
        accountTypes: "仅 Apple Wallet 支持的合格账户",
        requirements: "需要 Apple Developer Program、App Store Finance 分类（美国或英国）、按 Bundle ID 申请的 FinanceKit entitlement；还需用户在系统内明确授权",
        isAvailableInThisBuild: false,
        availabilityNote: "当前构建未申请 FinanceKit entitlement，且免费签名不支持该能力；未连接任何账户。"
    )

    static let plaid = FinancialProviderDescriptor(
        id: "plaid",
        name: "Plaid",
        summary: "通过服务端接入美国、加拿大及欧洲的银行数据",
        coverage: "美国/加拿大超过 10,000 家机构；欧洲另有覆盖范围。并非全球所有市场统一可用。",
        accountTypes: "取决于机构、国家与产品开通情况（Balance / Transactions / Auth 等）",
        requirements: "需要服务端保存 client secret、用户授权流程、合规与商业合同；不能把密钥放进 iOS 客户端",
        isAvailableInThisBuild: false,
        availabilityNote: "未配置服务端，未连接。Plaid 覆盖与按量计费以合同和最新机构页面为准。"
    )

    static let regionalOpenBanking = FinancialProviderDescriptor(
        id: "regional.openbanking",
        name: "Regional Open Banking",
        summary: "按市场接入本地持牌 Open Banking / 账户信息服务",
        coverage: "英国、欧洲及其他市场的区域性服务商；各国覆盖与牌照要求不同",
        accountTypes: "以当地授权范围和机构支持为准",
        requirements: "需要当地商业合同、服务端回调、强客户认证与合规审查",
        isAvailableInThisBuild: false,
        availabilityNote: "未签约服务商，未连接。"
    )

    static let statementImport = FinancialProviderDescriptor(
        id: "statement.import",
        name: "Statement Import",
        summary: "导入银行或钱包导出的账单文件",
        coverage: "取决于文件格式与解析器，不受银行 API 覆盖限制",
        accountTypes: "需要用户下载并手动导入的文件",
        requirements: "需要文件解析、重复交易识别与用户确认；当前版本尚未实现导入器",
        isAvailableInThisBuild: false,
        availabilityNote: "当前构建尚未实现文件导入，未连接。"
    )

    static let all: [FinancialProviderDescriptor] = [
        manual.descriptor,
        financeKit,
        plaid,
        regionalOpenBanking,
        statementImport
    ]

    static let connectedCandidates: [FinancialProviderDescriptor] = [
        financeKit,
        plaid,
        regionalOpenBanking,
        statementImport
    ]

    static func provider(for account: Account) -> FinancialConnectionProvider {
        switch account.providerDisplayName {
        case ManualAccountProvider.manualName:
            return manual
        case "Apple FinanceKit":
            return UnavailableBankProvider(descriptor: financeKit)
        case "Plaid":
            return UnavailableBankProvider(descriptor: plaid)
        default:
            return UnconfiguredConnectionProvider(
                descriptor: FinancialProviderDescriptor(
                    id: "account.\(account.id.uuidString)",
                    name: account.providerDisplayName,
                    summary: "账户声明的连接服务",
                    coverage: "未知",
                    accountTypes: "未知",
                    requirements: "需要服务端或 Apple entitlement",
                    isAvailableInThisBuild: false,
                    availabilityNote: "当前构建未配置该服务，无法同步。"
                )
            )
        }
    }
}

extension ManualAccountProvider {
    /// The descriptor name used by `provider(for:)`.
    static let manualName = "Manual"
}

// MARK: - Balance sync

struct AccountSyncOutcome: Equatable {
    let status: FinancialConnectionStatus
    let freshness: FinancialDataFreshness
    let lastSyncedAt: Date?
    let balance: Decimal?
    let message: String
}

@MainActor
enum AccountBalanceSyncService {
    /// Syncs one account. Manual accounts record a local balance snapshot and
    /// timestamp. Real providers are resolved through the catalog and fail closed
    /// when not entitled/configured, so the UI can show an honest state.
    static func sync(
        account: Account,
        derivedBalance: Decimal,
        context: ModelContext,
        provider: FinancialConnectionProvider? = nil
    ) async -> AccountSyncOutcome {
        let resolvedProvider = provider ?? FinancialProviderCatalog.provider(for: account)
        let now = Date()
        let request = FinancialSyncRequest(
            accountID: account.id,
            currencyCode: account.displayCurrencyCode,
            localBalance: derivedBalance
        )

        if resolvedProvider.descriptor.id == ManualAccountProvider.identifier {
            account.connectionStatus = .manual
            account.dataFreshness = .manual
            account.lastSyncedAt = now
            account.lastBalance = derivedBalance
            account.providerName = resolvedProvider.descriptor.name
            do {
                try context.save()
                return AccountSyncOutcome(
                    status: .manual,
                    freshness: .manual,
                    lastSyncedAt: now,
                    balance: derivedBalance,
                    message: "已更新本地余额快照"
                )
            } catch {
                context.rollback()
                return AccountSyncOutcome(
                    status: .failed,
                    freshness: .unknown,
                    lastSyncedAt: account.lastSyncedAt,
                    balance: account.lastBalance,
                    message: "保存同步结果失败，请稍后重试"
                )
            }
        }

        account.connectionStatus = .syncing
        do {
            try context.save()
        } catch {
            context.rollback()
        }

        do {
            let snapshot = try await resolvedProvider.fetchBalance(for: request)
            account.lastBalance = snapshot.balance
            account.lastSyncedAt = snapshot.observedAt
            account.connectionStatus = .connected
            account.dataFreshness = .fresh
            account.providerName = resolvedProvider.descriptor.name
            try context.save()
            return AccountSyncOutcome(
                status: .connected,
                freshness: .fresh,
                lastSyncedAt: snapshot.observedAt,
                balance: snapshot.balance,
                message: "余额已同步"
            )
        } catch let error as FinancialConnectionError {
            let status: FinancialConnectionStatus
            switch error {
            case .reauthorizationRequired:
                status = .reauthorizationRequired
            case .unavailable:
                status = .unavailable
            case .providerNotConfigured, .network:
                status = .failed
            }
            account.connectionStatus = status
            account.dataFreshness = .stale
            do {
                try context.save()
            } catch {
                context.rollback()
            }
            return AccountSyncOutcome(
                status: status,
                freshness: .stale,
                lastSyncedAt: account.lastSyncedAt,
                balance: account.lastBalance,
                message: error.localizedDescription
            )
        } catch {
            account.connectionStatus = .failed
            account.dataFreshness = .stale
            try? context.save()
            return AccountSyncOutcome(
                status: .failed,
                freshness: .stale,
                lastSyncedAt: account.lastSyncedAt,
                balance: account.lastBalance,
                message: "同步失败，请稍后重试"
            )
        }
    }
}

// MARK: - Transaction import contract

struct ImportedTransactionDraft: Equatable {
    let externalID: String
    let amount: Decimal
    let currencyCode: String
    let date: Date
    let merchant: String
    let categoryHint: String?
}

/// Provider-independent transaction import boundary. A real implementation
/// must run through a server or an Apple-entitled on-device store; the manual
/// app does not import transactions from a bank in this build.
protocol TransactionImportService {
    func importTransactions(
        for account: Account,
        since: Date?
    ) async throws -> [ImportedTransactionDraft]
}

struct UnavailableTransactionImportService: TransactionImportService {
    let providerName: String

    func importTransactions(
        for account: Account,
        since: Date?
    ) async throws -> [ImportedTransactionDraft] {
        throw FinancialConnectionError.providerNotConfigured(providerName)
    }
}

enum TransactionImportRegistry {
    static func importer(for account: Account) -> TransactionImportService {
        switch account.providerDisplayName {
        case ManualAccountProvider.manualName:
            return UnavailableTransactionImportService(providerName: "Manual")
        default:
            return UnavailableTransactionImportService(providerName: account.providerDisplayName)
        }
    }
}
