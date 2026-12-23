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
