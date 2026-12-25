import SwiftData
import SwiftUI

struct AccountConnectionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let account: Account

    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]

    @State private var message: String?
    @State private var isSyncing = false

    private var derivedBalance: Decimal {
        FinanceCalculator.balances(
            accounts: [account],
            transactions: transactions,
            transfers: transfers
        )[account.id] ?? account.initialBalance
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                FinFlowSheetHeader(
                    title: "连接状态",
                    closeAccessibilityLabel: "关闭连接状态",
                    onClose: { dismiss() }
                )

                BankCardView(
                    presentation: BankCardPresentation(
                        account: account,
                        balance: derivedBalance,
                        isDefault: account.isDefaultAccount == true
                    )
                )

                statusSection

                VStack(spacing: FinFlowLayout.groupSpacing) {
                    Button {
                        sync()
                    } label: {
                        HStack(spacing: FinFlowLayout.tightSpacing) {
                            if isSyncing {
                                ProgressView()
                                    .tint(FinFlowColor.onBrand)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text(LocalizedStringKey(isSyncing ? "正在同步…" : "立即同步"))
                        }
                        .font(FinFlowFont.strong)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(FFPrimaryButtonStyle())
                    .disabled(isSyncing)
                    .accessibilityIdentifier("connection.sync")

                    HStack(spacing: FinFlowLayout.groupSpacing) {
                        Button {
                            message = "该账户没有已配置的真实金融连接，无法重新授权。"
                        } label: {
                            Label("重新授权", systemImage: "person.badge.key")
                                .font(FinFlowFont.caption)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(!account.connectionStatus.isConnected)
                        .accessibilityIdentifier("connection.reauthorize")

                        Button(role: .destructive) {
                            message = "该账户没有已配置的真实金融连接，无法断开。"
                        } label: {
                            Label("断开连接", systemImage: "link.badge.minus")
                                .font(FinFlowFont.caption)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(!account.connectionStatus.isConnected)
                        .accessibilityIdentifier("connection.disconnect")
                    }
                    .tint(FinFlowColor.textSecondary)
                }

                if let message {
                    Label(message, systemImage: "info.circle")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .padding(.top, FinFlowSpacing.lg)
            .padding(.bottom, FinFlowSpacing.xl)
        }
        .background(FinFlowColor.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.background)
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            Text("当前状态")
                .font(FinFlowFont.caption.weight(.semibold))
                .foregroundStyle(FinFlowColor.textSecondary)

            statusRow(
                title: "连接状态",
                value: account.connectionStatus.title,
                symbol: account.connectionStatus.symbolName,
                tint: account.connectionStatus.isConnected ? FinFlowColor.income : FinFlowColor.textSecondary
            )
            statusRow(
                title: "服务提供方",
                value: account.providerDisplayName == ManualAccountProvider.manualName
                    ? "手动账户"
                    : account.providerDisplayName,
                symbol: "building.columns",
                tint: FinFlowColor.textSecondary
            )
            statusRow(
                title: "数据新鲜度",
                value: account.dataFreshness.title,
                symbol: "clock",
                tint: FinFlowColor.textSecondary
            )
            statusRow(
                title: "上次同步",
                value: account.lastSyncedAt.map { FinFlowFormat.longDate($0) } ?? "尚未同步",
                symbol: "clock.arrow.circlepath",
                tint: FinFlowColor.textSecondary
            )
            if let lastBalance = account.lastBalance {
                statusRow(
                    title: "上次同步余额",
                    value: FinFlowFormat.money(lastBalance),
                    symbol: "banknote",
                    tint: FinFlowColor.textSecondary
                )
            }
        }
        .padding(FinFlowLayout.groupSpacing)
        .ffInputCard()
    }

    private func statusRow(title: String, value: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 22)
            Text(LocalizedStringKey(title))
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            Spacer(minLength: FinFlowLayout.tightSpacing)
            Text(LocalizedStringKey(value))
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private func sync() {
        guard !isSyncing else { return }
        isSyncing = true
        let balance = derivedBalance
        Task { @MainActor in
            let outcome = await AccountBalanceSyncService.sync(
                account: account,
                derivedBalance: balance,
                context: modelContext
            )
            isSyncing = false
            message = outcome.message
        }
    }
}
