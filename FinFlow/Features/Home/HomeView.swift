import SwiftData
import SwiftUI

private enum HomeSheet: Identifiable {
    case pulse
    case wallet
    case budgets
    case goals
    case entry(LedgerEntry)

    var id: String {
        switch self {
        case .pulse: "pulse"
        case .wallet: "wallet"
        case .budgets: "budgets"
        case .goals: "goals"
        case .entry(let entry): "entry-\(entry.id.uuidString)"
        }
    }
}

struct HomeView: View {
    let onAdd: (TransactionKind) -> Void
    let onOpenProfile: () -> Void
    let onShowAllTransactions: () -> Void

    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \SavingsGoal.createdAt, order: .reverse) private var goals: [SavingsGoal]

    @AppStorage("finflow.hideAmounts") private var hideAmounts = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var now = Date()
    @State private var activeSheet: HomeSheet?

    /// Personal-assets mode is data-driven: an account in SwiftData means the
    /// user has configured assets. The DEBUG hook lets CI exercise the degraded
    /// UI without touching the store; it is compiled out of Release.
    private var effectiveAccounts: [Account] {
        #if DEBUG
        if ProcessInfo.processInfo.environment["FINFLOW_DEBUG_NO_ASSETS"] == "1" {
            return []
        }
        #endif
        return accounts
    }

    var body: some View {
        let viewModel = HomeViewModel(
            accounts: effectiveAccounts,
            transactions: transactions,
            transfers: transfers,
            profile: profiles.first
        )
        let snapshot = viewModel.snapshot(now: now, masked: hideAmounts)
        let hasPersonalAssets = snapshot.assetMode == .personalAssets

        NavigationStack {
            FFCollapsiblePage(
                title: "首页",
                subtitle: homeSubtitle(name: viewModel.displayName),
                contentSpacing: FinFlowSpacing.lg,
                leading: {
                    profileButton(initial: viewModel.avatarInitial)
                },
                trailing: {
                    topActions(snapshot: snapshot)
                }
            ) {
                homeContent(
                    viewModel: viewModel,
                    snapshot: snapshot,
                    hasPersonalAssets: hasPersonalAssets
                )
            }
            .toolbar(.hidden, for: .navigationBar)
            .environment(\.finFlowHideAmounts, hideAmounts)
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .pulse:
                    FinancePulseSheet(items: snapshot.pulseItems)
                case .wallet:
                    WalletView()
                case .budgets:
                    BudgetsView()
                case .goals:
                    SavingsGoalsView()
                case .entry(let entry):
                    EntryDetailSheet(entry: entry)
                }
            }
            .onAppear {
                now = .now
            }
        }
    }

    private func homeSubtitle(name: String) -> String {
        "\(FinFlowFormat.greeting(for: now))，\(name) · \(FinFlowFormat.topBarDate(now))"
    }

    private func profileButton(initial: String) -> some View {
        Button(action: onOpenProfile) {
            Text(initial)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(FinFlowColor.ink)
                .frame(width: 36, height: 36)
                .background(Circle().fill(FinFlowColor.surfaceMuted))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.92))
        .accessibilityLabel("个人中心")
    }

    private func topActions(snapshot: HomeSnapshot) -> some View {
        HStack(spacing: 0) {
            Button {
                FinFlowHaptics.selection()
                activeSheet = .pulse
            } label: {
                Image(systemName: "bell")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 44, height: 44)
                    .overlay(alignment: .topTrailing) {
                        if !snapshot.pulseItems.isEmpty {
                            Circle()
                                .fill(FinFlowColor.brandInk)
                                .frame(width: 7, height: 7)
                                .overlay(Circle().strokeBorder(FinFlowColor.background, lineWidth: 1.5))
                                .offset(x: -11, y: 10)
                        }
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.90, pressedOpacity: 0.85))
            .accessibilityLabel(snapshot.pulseItems.isEmpty ? "财务动态" : "财务动态，有新内容")

            Button {
                FinFlowHaptics.selection()
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                    hideAmounts.toggle()
                }
            } label: {
                Image(systemName: hideAmounts ? "eye.slash" : "eye")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.90, pressedOpacity: 0.85))
            .accessibilityLabel(hideAmounts ? "显示金额" : "隐藏金额")
        }
    }

    private func homeContent(
        viewModel: HomeViewModel,
        snapshot: HomeSnapshot,
        hasPersonalAssets: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: FinFlowSpacing.lg) {
            // The balance card is warm-charcoal with its own inner padding, so
            // the tilt clip follows the card radius.
            FFTiltPanel(cornerRadius: FinFlowRadius.card, maxTilt: 4) {
                if hasPersonalAssets {
                    BalanceCard(
                        totalBalance: snapshot.totalBalance,
                        monthIncome: snapshot.monthIncome,
                        monthExpense: snapshot.monthExpense,
                        monthNet: snapshot.monthNet,
                        assetChange: snapshot.assetChange,
                        accountCount: snapshot.accountCount,
                        savingsRate: snapshot.savingsRate,
                        onTap: {
                            FinFlowHaptics.selection()
                            activeSheet = .wallet
                        }
                    )
                } else {
                    SpendingOverviewCard(
                        monthTitle: snapshot.monthTitle,
                        monthIncome: snapshot.monthIncome,
                        monthExpense: snapshot.monthExpense,
                        monthNet: snapshot.monthNet,
                        savingsRate: snapshot.savingsRate,
                        previousMonthExpense: snapshot.previousMonthExpense
                    )
                }
            }
            .ffStaggeredAppear(0)

            QuickActionsCard(
                onAddExpense: { onAdd(.expense) },
                onAddIncome: { onAdd(.income) },
                onTransfer: { onAdd(.transfer) },
                onShowWallet: {
                    FinFlowHaptics.selection()
                    activeSheet = .wallet
                },
                showsTransfer: hasPersonalAssets
            )
            .ffCard(radius: 20, padding: 6)
            .ffStaggeredAppear(1)

            HomeBudgetCapsule(
                budgets: budgets,
                transactions: transactions,
                month: now,
                onManage: {
                    FinFlowHaptics.selection()
                    activeSheet = .budgets
                }
            )
            .ffStaggeredAppear(2)

            SpendingTrendCard(viewModel: viewModel, now: now)
                .ffCard(radius: FinFlowRadius.card, padding: 18)
                .ffStaggeredAppear(3)

            RecentTransactionsSection(
                entries: snapshot.recentEntries,
                now: now,
                onSelect: { entry in
                    activeSheet = .entry(entry)
                },
                onShowAll: onShowAllTransactions
            )
            .ffStaggeredAppear(4)

            HomeGoalSection(
                goals: goals,
                now: now,
                onManage: {
                    FinFlowHaptics.selection()
                    activeSheet = .goals
                }
            )
            .ffStaggeredAppear(5)

            privacyFootnote
                .ffStaggeredAppear(6)
        }
    }

    private var privacyFootnote: some View {
        HStack(spacing: FinFlowLayout.tightSpacing) {
            Image(systemName: "lock.fill")
                .font(.system(size: 9, weight: .semibold))
            Text("数据仅保存在本机 · 统计由真实账单实时计算")
                .font(FinFlowFont.caption)
        }
        .foregroundStyle(FinFlowColor.textTertiary)
        .frame(maxWidth: .infinity)
        .padding(.top, FinFlowSpacing.xs)
        .accessibilityElement(children: .combine)
    }
}
