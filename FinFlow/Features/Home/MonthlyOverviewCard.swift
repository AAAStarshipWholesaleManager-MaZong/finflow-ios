import SwiftUI

struct MonthlyOverviewCard: View {
    let monthTitle: String
    let monthIncome: Decimal
    let monthExpense: Decimal
    let monthNet: Decimal
    let savingsRate: Double

    @Environment(\.finFlowHideAmounts) private var hideAmounts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("本月概览")
                    .font(FinFlowFont.sectionTitle)
                    .foregroundStyle(FinFlowColor.ink)

                Spacer()

                Text(monthTitle)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FinFlowColor.brandInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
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

            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .firstTextBaseline) {
                    Text("储蓄率")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Spacer()
                    Text(savingsRateLabel)
                        .font(.system(size: 13, weight: .semibold))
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
        .ffCard(radius: FinFlowRadius.card, padding: 18)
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
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Circle()
                    .fill(dotTint)
                    .frame(width: 6, height: 6)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            MoneyText(
                amount: amount,
                sign: .none,
                font: .system(size: 15.5, weight: .semibold),
                color: tint
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(width: 0.8, height: 30)
            .padding(.horizontal, 10)
    }
}
