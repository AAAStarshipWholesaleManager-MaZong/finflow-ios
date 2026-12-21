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
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(FinFlowColor.textTertiary)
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
        .presentationCornerRadius(32)
        .presentationBackground(FinFlowColor.background)
    }

    private func summaryCard(total: Decimal, accountCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("总资产")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(FinFlowColor.textSecondary)
                Spacer()
                Text("\(accountCount) 个账户")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }

            MoneyText(
                amount: total,
                sign: .none,
                font: .system(size: 32, weight: .semibold),
                color: FinFlowColor.ink
            )
            .accessibilityHint(hideAmounts ? "金额已隐藏" : "")
        }
        .padding(18)
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                .strokeBorder(FinFlowColor.hairline.opacity(0.78), lineWidth: 0.8)
        )
        .shadow(color: FinFlowColor.cardShadow, radius: 18, x: 0, y: 8)
    }

    private func accountsCard(_ balances: [AccountBalance]) -> some View {
        VStack(spacing: 0) {
            ForEach(balances) { account in
                HStack(spacing: 12) {
                    let tint = Color(hexString: account.colorHex)

                    ZStack {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(tint.opacity(0.12))
                        Image(systemName: account.icon)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(tint)
                    }
                    .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(account.name)
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(FinFlowColor.ink)
                            .lineLimit(1)
                        Text(account.type.title)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(FinFlowColor.textSecondary)
                    }

                    Spacer(minLength: 8)

                    MoneyText(
                        amount: account.balance,
                        sign: .none,
                        font: .system(size: 15, weight: .semibold),
                        color: account.balance < 0 ? FinFlowColor.expense : FinFlowColor.ink
                    )
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)

                if account.id != balances.last?.id {
                    Rectangle()
                        .fill(FinFlowColor.hairline)
                        .frame(height: 0.8)
                        .padding(.leading, 66)
                }
            }
        }
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                .strokeBorder(FinFlowColor.hairline.opacity(0.78), lineWidth: 0.8)
        )
        .shadow(color: FinFlowColor.cardShadow, radius: 18, x: 0, y: 8)
    }
}
