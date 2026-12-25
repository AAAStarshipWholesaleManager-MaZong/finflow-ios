import SwiftUI

/// Month summary section. It sits directly on the page background (no white
/// card) and is separated from neighbouring sections by spacing and hairlines.
struct MonthlyOverviewCard: View {
    let monthTitle: String
    let monthIncome: Decimal
    let monthExpense: Decimal
    let monthNet: Decimal
    let savingsRate: Double

    @Environment(\.finFlowHideAmounts) private var hideAmounts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text("本月概览")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)

                Spacer()

                Text(monthTitle)
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.brandInk)
                    .padding(.horizontal, FinFlowLayout.groupSpacing)
                    .padding(.vertical, FinFlowLayout.microSpacing)
                    .background(Capsule().fill(FinFlowColor.brand.opacity(0.10)))
            }

            HStack(alignment: .top, spacing: 0) {
                metric(title: "收入", amount: monthIncome, tint: FinFlowColor.income, dotTint: FinFlowColor.income)
                metricDivider
                metric(title: "支出", amount: monthExpense, tint: FinFlowColor.expense, dotTint: FinFlowColor.expense)
                metricDivider
                metric(
                    title: "净结余",
                    amount: monthNet,
                    tint: monthNet >= 0 ? FinFlowColor.ink : FinFlowColor.expense,
                    dotTint: monthNet >= 0 ? FinFlowColor.neutralAccent : FinFlowColor.expense
                )
            }

            Rectangle()
                .fill(FinFlowColor.hairline)
                .frame(height: 0.8)

            VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                HStack(alignment: .firstTextBaseline) {
                    Text("储蓄率")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Spacer()
                    Text(savingsRateLabel)
                        .font(FinFlowFont.label)
                        .monospacedDigit()
                        .foregroundStyle(FinFlowColor.ink)
                }

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(FinFlowColor.surfaceMuted)
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [FinFlowColor.brand, FinFlowColor.brandSecondary],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(6, proxy.size.width * progress))
                            .opacity(hideAmounts ? 0.28 : 1)
                    }
                }
                .frame(height: 6)
                .animation(reduceMotion ? nil : FinFlowMotion.value, value: progress)
                .accessibilityHidden(true)
            }
        }
    }

    private var savingsRateLabel: String {
        guard !hideAmounts else { return "•••" }
        guard monthIncome > 0 else { return "—" }
        return FinFlowFormat.percent(savingsRate)
    }

    private var progress: CGFloat {
        guard !hideAmounts, monthIncome > 0 else { return 0 }
        return CGFloat(min(max(savingsRate, 0), 1))
    }

    private func metric(
        title: String,
        amount: Decimal,
        tint: Color,
        dotTint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            HStack(spacing: FinFlowLayout.microSpacing) {
                Circle()
                    .fill(dotTint)
                    .frame(width: 6, height: 6)
                Text(LocalizedStringKey(title))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            MoneyText(
                amount: amount,
                sign: .none,
                font: FinFlowFont.label,
                color: tint
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(width: 0.8, height: 34)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }
}
