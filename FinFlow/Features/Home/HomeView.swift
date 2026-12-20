import SwiftData
import SwiftUI

private enum HomeSheet: Identifiable {
    case pulse
    case assets
    case entry(LedgerEntry)

    var id: String {
        switch self {
        case .pulse: "pulse"
        case .assets: "assets"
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

    @AppStorage("finflow.hideAmounts") private var hideAmounts = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var now = Date()
    @State private var activeSheet: HomeSheet?

    var body: some View {
        let viewModel = HomeViewModel(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers,
            profile: profiles.first
        )
        let snapshot = viewModel.snapshot(now: now, masked: hideAmounts)

        NavigationStack {
            ZStack {
                FinFlowBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        greeting
                            .padding(.top, 4)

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

                        QuickActionsCard(
                            onAddExpense: { onAdd(.expense) },
                            onAddIncome: { onAdd(.income) },
                            onTransfer: { onAdd(.transfer) },
                            onShowAll: onShowAllTransactions
                        )

                        MonthlyOverviewCard(
                            monthTitle: snapshot.monthTitle,
                            monthIncome: snapshot.monthIncome,
                            monthExpense: snapshot.monthExpense,
                            monthNet: snapshot.monthNet,
                            savingsRate: snapshot.savingsRate
                        )

                        RecentTransactionsSection(
                            entries: snapshot.recentEntries,
                            now: now,
                            onSelect: { entry in
                                activeSheet = .entry(entry)
                            },
                            onShowAll: onShowAllTransactions
                        )

                        SpendingTrendCard(viewModel: viewModel, now: now)

                        privacyFootnote
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 124)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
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
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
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
                case .entry(let entry):
                    EntryDetailSheet(entry: entry)
                }
            }
            .onAppear {
                now = .now
            }
        }
    }

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("欢迎回来")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(FinFlowColor.ink)
                .tracking(-0.2)

            Text("这是你本月的财务概览。")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(FinFlowColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var privacyFootnote: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.fill")
                .font(.system(size: 9, weight: .semibold))
            Text("数据仅保存在本机 · 统计由真实账单实时计算")
                .font(.system(size: 10.5, weight: .medium))
        }
        .foregroundStyle(FinFlowColor.textTertiary)
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
        .accessibilityElement(children: .combine)
    }
}
