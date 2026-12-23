import SwiftUI

struct AssetDetailSheet: View {
    let viewModel: HomeViewModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.finFlowHideAmounts) private var hideAmounts

    var body: some View {
        let balances = viewModel.accountBalances()
        let total = balances.reduce(Decimal.zero) { $0 + $1.balance }

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FinFlowSheetHeader(
                    title: "资产详情",
                    subtitle: "余额由初始余额、全部收支和账户转账实时计算。",
                    closeAccessibilityLabel: "关闭资产详情",
                    onClose: { dismiss() }
                )

                summaryCard(total: total, accountCount: balances.count)

                accountsCard(balances)

                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.top, 1)
                    Text("账户之间的转账只移动资金，不计入收入或支出。")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 4)
            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .padding(.top, FinFlowSpacing.xs)
            .padding(.bottom, FinFlowSpacing.xl)
        }
        .background(FinFlowColor.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.background)
    }

    private func summaryCard(total: Decimal, accountCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("总资产")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Spacer()
                Text("\(accountCount) 个账户")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            MoneyText(
                amount: total,
                sign: .none,
                font: FinFlowFont.amountHero,
                color: FinFlowColor.ink
            )
            .accessibilityHint(hideAmounts ? "金额已隐藏" : "")
        }
        .padding(.vertical, FinFlowLayout.tightSpacing)
    }

    private func accountsCard(_ balances: [AccountBalance]) -> some View {
        VStack(spacing: 0) {
            ForEach(balances) { account in
                HStack(spacing: FinFlowLayout.groupSpacing) {
                    Image(systemName: account.icon)
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(width: 24)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(account.name)
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.ink)
                            .lineLimit(1)
                        Text(account.type.title)
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                    }

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    MoneyText(
                        amount: account.balance,
                        sign: .none,
                        font: FinFlowFont.strong,
                        color: account.balance < 0 ? FinFlowColor.expense : FinFlowColor.ink
                    )
                }
                .padding(.horizontal, FinFlowLayout.groupSpacing)
                .padding(.vertical, FinFlowLayout.groupSpacing)
                .accessibilityElement(children: .combine)

                if account.id != balances.last?.id {
                    Rectangle()
                        .fill(FinFlowColor.hairline)
                        .frame(height: 0.5)
                        .padding(.leading, FinFlowLayout.groupSpacing + 36)
                }
            }
        }
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
        )
    }
}
