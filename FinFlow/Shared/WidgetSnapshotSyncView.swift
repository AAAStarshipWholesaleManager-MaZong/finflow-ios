import CryptoKit
import Foundation
import SwiftData
import SwiftUI
import WidgetKit

/// Invisible observer placed behind the tab content. Whenever the ledger
/// changes it writes a small summary into the shared app-group defaults and
/// asks WidgetKit to refresh. No model or calculation logic lives here.
struct WidgetSnapshotSyncView: View {
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    private var calendar: Calendar { .current }

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onChange(of: fingerprint, initial: true) { _, _ in
                sync()
            }
    }

    /// Captures the fields the summary depends on, including edits to amounts
    /// and balances (which do not change object counts).
    private var fingerprint: String {
        var parts: [String] = []
        parts.append("accounts:\(accounts.count)")
        for account in accounts {
            parts.append("a:\(account.id.uuidString):\(account.initialBalance)")
        }
        parts.append("tx:\(transactions.count)")
        for transaction in transactions.prefix(400) {
            parts.append(
                "t:\(transaction.id.uuidString):\(transaction.amount):\(transaction.kindRaw):\(transaction.date.timeIntervalSince1970):\(transaction.account?.id.uuidString ?? "-")"
            )
        }
        parts.append("tr:\(transfers.count)")
        for transfer in transfers.prefix(200) {
            parts.append(
                "r:\(transfer.id.uuidString):\(transfer.amount):\(transfer.date.timeIntervalSince1970):\(transfer.fromAccount?.id.uuidString ?? "-"):\(transfer.toAccount?.id.uuidString ?? "-")"
            )
        }
        parts.append("b:\(budgets.count)")
        for budget in budgets {
            parts.append(
                "b:\(budget.id.uuidString):\(budget.amount):\(budget.startMonth.timeIntervalSince1970):\(budget.category?.id.uuidString ?? "-")"
            )
        }
        parts.append("p:\(profiles.first?.currencyCode ?? "CNY")")
        return parts.joined(separator: "|")
    }

    private func sync() {
        let now = Date()
        let total = FinanceCalculator.totalBalance(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        let summary = FinanceCalculator.monthSummary(
            transactions: transactions,
            containing: now,
            calendar: calendar
        )
        let active = FinanceCalculator.activeBudgets(
            budgets,
            forMonthContaining: now,
            calendar: calendar
        )
        let overall = active.first { $0.category == nil }
        let bounds = FinanceCalculator.monthBounds(containing: now, calendar: calendar)
        let budgetSpent = FinanceCalculator.expenseTotal(
            transactions: transactions,
            start: bounds.start,
            end: bounds.end
        )

        let snapshot = FinFlowWidgetSnapshot(
            totalBalance: total,
            monthIncome: summary.income,
            monthExpense: summary.expense,
            monthNet: summary.net,
            accountCount: accounts.count,
            hasAccounts: !accounts.isEmpty,
            overallBudgetLimit: overall?.amount,
            overallBudgetSpent: overall == nil ? nil : budgetSpent,
            updatedAt: now,
            currencyCode: profiles.first?.currencyCode ?? "CNY"
        )

        FinFlowWidgetStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - Cloud ledger summary

/// Compact, metadata-safe projection of the on-device ledger. Only aggregate
/// balances and the same card metadata already used by the wallet UI are
/// included: no full card number, CVV, PIN, attachments or transaction rows.
///
/// The iOS app writes this under Supabase Auth `user_metadata.finflow_ledger`.
/// The local admin console reads it with the server-only secret key and never
/// sees the ledger database itself.
struct FinFlowLedgerSnapshot: Encodable {
    struct Summary: Encodable {
        let totalBalance: String
        let assets: String
        let liabilities: String
        let accountCount: Int
        let currency: String
    }

    struct LedgerAccount: Encodable {
        let id: String
        let name: String
        let type: String
        let balance: String
        let initialBalance: String
        let currency: String
        let colorHex: String
        let icon: String
        let note: String
        let lastFour: String?
        let issuerId: String?
        let issuerName: String?
        let customIssuerName: String?
        let network: String?
        let themeId: String?
        let creditLimit: String?
        let isHidden: Bool
        let isDefault: Bool
        let sortOrder: Int
        let transactionCount: Int
        let createdAt: String
    }

    let version: Int
    var syncedAt: String
    let currency: String
    let summary: Summary
    let accounts: [LedgerAccount]

    func withSyncedAt(_ date: Date) -> FinFlowLedgerSnapshot {
        var copy = self
        copy.syncedAt = FinFlowISO8601.string(from: date)
        return copy
    }

    /// Stable across launches: the timestamp is excluded so an unchanged
    /// ledger is not re-uploaded every time the app opens.
    var fingerprint: String {
        var copy = self
        copy.syncedAt = ""
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(copy) else { return "" }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    var metadataObject: [String: Any]? {
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(self),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return object
    }

    static func make(
        accounts: [Account],
        transactions: [Transaction],
        transfers: [Transfer],
        profile: UserProfile?,
        now: Date = .now
    ) -> FinFlowLedgerSnapshot {
        let balances = FinanceCalculator.balances(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        let overview = FinanceCalculator.balanceOverview(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        let defaultCurrency = profile?.currencyCode ?? "CNY"

        var transactionCounts: [UUID: Int] = [:]
        for transaction in transactions {
            guard let accountID = transaction.account?.id else { continue }
            transactionCounts[accountID, default: 0] += 1
        }

        let ordered = accounts.sorted { lhs, rhs in
            let lhsOrder = lhs.sortOrder ?? 0
            let rhsOrder = rhs.sortOrder ?? 0
            if lhsOrder != rhsOrder { return lhsOrder < rhsOrder }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }

        let ledgerAccounts = ordered.map { account -> LedgerAccount in
            let issuer = CardIssuerRegistry.issuer(id: account.cardIssuerID)
                ?? CardIssuerRegistry.match(name: account.name)
            let customIssuer = account.customIssuerName?.trimmingCharacters(in: .whitespacesAndNewlines)
            let customIssuerName = customIssuer?.isEmpty == false ? customIssuer : nil
            let digits = (account.lastFourDigits ?? "").filter { $0.isNumber }
            let lastFour = digits.isEmpty ? nil : String(digits.suffix(4))
            let network = (account.cardNetworkRaw ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let theme = account.cardThemeID?.trimmingCharacters(in: .whitespacesAndNewlines)
            return LedgerAccount(
                id: account.id.uuidString,
                name: account.name,
                type: account.type.rawValue,
                balance: Self.decimalString(balances[account.id] ?? account.initialBalance),
                initialBalance: Self.decimalString(account.initialBalance),
                currency: account.displayCurrencyCode,
                colorHex: account.colorHex,
                icon: account.icon,
                note: account.note,
                lastFour: lastFour,
                issuerId: issuer?.id ?? account.cardIssuerID,
                issuerName: issuer?.localizedName ?? customIssuerName,
                customIssuerName: customIssuerName,
                network: network.isEmpty ? nil : network.lowercased(),
                themeId: theme?.isEmpty == false ? theme : nil,
                creditLimit: account.creditLimit.map { Self.decimalString($0) },
                isHidden: account.isHidden ?? false,
                isDefault: account.isDefaultAccount ?? false,
                sortOrder: account.sortOrder ?? 0,
                transactionCount: transactionCounts[account.id] ?? 0,
                createdAt: FinFlowISO8601.string(from: account.createdAt)
            )
        }

        return FinFlowLedgerSnapshot(
            version: 1,
            syncedAt: FinFlowISO8601.string(from: now),
            currency: defaultCurrency,
            summary: Summary(
                totalBalance: Self.decimalString(overview.total),
                assets: Self.decimalString(overview.assets),
                liabilities: Self.decimalString(overview.liabilities),
                accountCount: accounts.count,
                currency: defaultCurrency
            ),
            accounts: ledgerAccounts
        )
    }

    private static func decimalString(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).stringValue
    }
}

/// Invisible observer that mirrors the local ledger summary into the signed-in
/// Supabase account. Debounced so rapid edits produce one upload, and cancelled
/// automatically whenever the fingerprint changes or the view disappears.
struct LedgerCloudSyncView: View {
    @Environment(FinFlowSession.self) private var session
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    private var snapshot: FinFlowLedgerSnapshot {
        FinFlowLedgerSnapshot.make(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers,
            profile: profiles.first
        )
    }

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .task(id: snapshot.fingerprint) {
                guard session.isEmailAccount, session.usesSupabaseAuth else { return }
                let current = snapshot
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                guard !Task.isCancelled else { return }
                try? await session.syncLedgerMetadata(current.withSyncedAt(.now))
            }
    }
}
