import SwiftData
import SwiftUI

private enum HomeSheet: Identifiable {
    case pulse
    case assets
    case budgets
    case entry(LedgerEntry)

    var id: String {
        switch self {
        case .pulse: "pulse"
        case .assets: "assets"
        case .budgets: "budgets"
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
            ZStack {
                FinFlowBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                        greeting(for: snapshot.assetMode)
                            .padding(.top, FinFlowLayout.microSpacing)
                            .ffStaggeredAppear(0)

                        FFTiltPanel(cornerRadius: FinFlowRadius.container) {
                            if hasPersonalAssets {
                                BalanceCard(
                                    totalBalance: snapshot.totalBalance,
                                    monthIncome: snapshot.monthIncome,
                                    monthExpense: snapshot.monthExpense,
                                    monthNet: snapshot.monthNet,
                                    assetChange: snapshot.assetChange,
                                    accountCount: snapshot.accountCount,
                                    onTap: {
                                        FinFlowHaptics.selection()
                                        activeSheet = .assets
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
                        .ffStaggeredAppear(1)

                        QuickActionsCard(
                            onAddExpense: { onAdd(.expense) },
                            onAddIncome: { onAdd(.income) },
                            onTransfer: { onAdd(.transfer) },
                            onShowAll: onShowAllTransactions,
                            showsTransfer: hasPersonalAssets
                        )
                        .ffStaggeredAppear(2)

                        HomeBudgetCapsule(
                            budgets: budgets,
                            transactions: transactions,
                            month: now,
                            onManage: {
                                FinFlowHaptics.selection()
                                activeSheet = .budgets
                            }
                        )
                        .ffStaggeredAppear(3)

                        FinFlowDivider()

                        if hasPersonalAssets {
                            MonthlyOverviewCard(
                                monthTitle: snapshot.monthTitle,
                                monthIncome: snapshot.monthIncome,
                                monthExpense: snapshot.monthExpense,
                                monthNet: snapshot.monthNet,
                                savingsRate: snapshot.savingsRate
                            )
                            .ffStaggeredAppear(4)

                            FinFlowDivider()
                        }

                        RecentTransactionsSection(
                            entries: snapshot.recentEntries,
                            now: now,
                            onSelect: { entry in
                                activeSheet = .entry(entry)
                            },
                            onShowAll: onShowAllTransactions
                        )
                        .ffStaggeredAppear(5)

                        FinFlowDivider()

                        SpendingTrendCard(viewModel: viewModel, now: now)
                            .ffStaggeredAppear(6)

                        privacyFootnote
                            .ffStaggeredAppear(7)
                    }
                    .padding(.horizontal, FinFlowLayout.pageHorizontal)
                    .padding(.top, FinFlowSpacing.xs)
                    .padding(.bottom, FinFlowLayout.moduleSpacing)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    // Keeps the last transaction / footnote above the floating bar.
                    Color.clear
                        .frame(height: FinFlowLayout.contentBottomInset)
                        .accessibilityHidden(true)
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    HomeTopBar(
                        name: viewModel.displayName,
                        avatarInitial: viewModel.avatarInitial,
                        now: now,
                        hasUpdates: !snapshot.pulseItems.isEmpty,
                        hideAmounts: hideAmounts,
                        onProfile: onOpenProfile,
                        onPulse: {
                            FinFlowHaptics.selection()
                            activeSheet = .pulse
                        },
                        onToggleAmounts: {
                            FinFlowHaptics.selection()
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                                hideAmounts.toggle()
                            }
                        }
                    )
                    .padding(.horizontal, FinFlowLayout.pageHorizontal)
                    .padding(.top, FinFlowLayout.microSpacing)
                    .padding(.bottom, FinFlowLayout.tightSpacing)
                    .background(FinFlowColor.background.ignoresSafeArea(edges: .top))
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .environment(\.finFlowHideAmounts, hideAmounts)
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .pulse:
                    FinancePulseSheet(items: snapshot.pulseItems)
                case .assets:
                    AssetDetailSheet(viewModel: viewModel)
                case .budgets:
                    BudgetsView()
                case .entry(let entry):
                    EntryDetailSheet(entry: entry)
                }
            }
            .onAppear {
                now = .now
            }
        }
    }

    private func greeting(for mode: HomeAssetMode) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            Text("欢迎回来")
                .font(FinFlowFont.title)
                .foregroundStyle(FinFlowColor.ink)

            Text(
                mode == .personalAssets
                    ? "这是你本月的财务概览。"
                    : "这是你本月的日常花销概览。"
            )
            .font(FinFlowFont.caption)
            .foregroundStyle(FinFlowColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
