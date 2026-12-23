import SwiftUI

/// Quiet hero surface: no gradient, no illustration, no card frame. The
/// typography and a single hairline establish the hierarchy.
private struct HeroSurface<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Personal-assets mode: the total figure is the first visual anchor, followed
/// by a plain-language month delta and three tabular metrics.
struct BalanceCard: View {
    let totalBalance: Decimal
    let monthIncome: Decimal
    let monthExpense: Decimal
    let monthNet: Decimal
    let assetChange: Decimal
    let accountCount: Int
    let savingsRate: Double
    let onTap: () -> Void

    @Environment(\.finFlowHideAmounts) private var hideAmounts

    var body: some View {
        Button(action: onTap) {
            content
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.99, pressedOpacity: 0.92))
        .accessibilityHint("查看各账户余额")
        .accessibilityIdentifier("home.balanceCard")
    }

    private var content: some View {
        HeroSurface {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                    Text("总资产")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    HStack(spacing: FinFlowLayout.microSpacing) {
                        Text("\(accountCount) 个账户")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                }

                MoneyText(
                    amount: totalBalance,
                    sign: .none,
                    font: FinFlowFont.amountHero,
                    color: FinFlowColor.ink
                )
                .padding(.top, FinFlowLayout.tightSpacing)

                deltaLine
                    .padding(.top, FinFlowLayout.tightSpacing)

                FinFlowDivider()
                    .padding(.top, FinFlowLayout.moduleSpacing)

                HStack(alignment: .top, spacing: 0) {
                    metric(title: "收入", amount: monthIncome, tint: FinFlowColor.income)
                    metricDivider
                    metric(title: "支出", amount: monthExpense, tint: FinFlowColor.expense)
                    metricDivider
                    metric(
                        title: "净结余",
                        amount: monthNet,
                        tint: monthNet >= 0 ? FinFlowColor.ink : FinFlowColor.expense
                    )
                }
                .padding(.top, FinFlowLayout.groupSpacing)

                savingsLine
                    .padding(.top, FinFlowLayout.moduleSpacing)
            }
        }
    }

    private var deltaLine: some View {
        HStack(spacing: FinFlowLayout.microSpacing) {
            Image(systemName: assetChange >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(deltaTint)
            Text("较上月")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            MoneyText(
                amount: assetChange,
                sign: .automatic,
                font: FinFlowFont.caption,
                color: deltaTint
            )
        }
        .accessibilityElement(children: .combine)
    }

    private var deltaTint: Color {
        if assetChange > 0 { return FinFlowColor.income }
        if assetChange < 0 { return FinFlowColor.expense }
        return FinFlowColor.textSecondary
    }

    private var savingsLine: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text("本月储蓄率")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Spacer()
                Text(savingsRateLabel)
                    .font(FinFlowFont.label)
                    .monospacedDigit()
                    .foregroundStyle(FinFlowColor.ink)
            }

            FFProgressBar(progress: savingsProgress, tint: FinFlowColor.brand)
                .opacity(hideAmounts ? 0.28 : 1)
        }
        .accessibilityElement(children: .combine)
    }

    private var savingsRateLabel: String {
        guard !hideAmounts else { return "••••" }
        guard monthIncome > 0 else { return "—" }
        return FinFlowFormat.percent(savingsRate)
    }

    private var savingsProgress: Double {
        guard !hideAmounts, monthIncome > 0 else { return 0 }
        return min(max(savingsRate, 0), 1)
    }

    private func metric(title: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(title)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            MoneyText(
                amount: amount,
                sign: .none,
                font: FinFlowFont.strong,
                color: tint
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(width: 0.5, height: 34)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }
}

/// Degraded mode used when no personal accounts are configured. It keeps the
/// same open typographic treatment and replaces total assets with month
/// spending, while preserving income, net and savings rate.
struct SpendingOverviewCard: View {
    let monthTitle: String
    let monthIncome: Decimal
    let monthExpense: Decimal
    let monthNet: Decimal
    let savingsRate: Double
    let previousMonthExpense: Decimal

    @Environment(\.finFlowHideAmounts) private var hideAmounts

    private var expenseDelta: Decimal {
        monthExpense - previousMonthExpense
    }

    var body: some View {
        HeroSurface {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text("本月日常花销概览")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    Text(monthTitle)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }

                HStack(alignment: .firstTextBaseline) {
                    Text("本月花销")
                        .font(FinFlowFont.title)
                        .foregroundStyle(FinFlowColor.ink)
                    Spacer(minLength: FinFlowLayout.tightSpacing)
                    Text("支出")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
                .padding(.top, FinFlowLayout.groupSpacing)

                MoneyText(
                    amount: monthExpense,
                    sign: .none,
                    font: FinFlowFont.amountHero,
                    color: FinFlowColor.ink
                )
                .padding(.top, FinFlowLayout.microSpacing)

                deltaLine
                    .padding(.top, FinFlowLayout.tightSpacing)

                FinFlowDivider()
                    .padding(.top, FinFlowLayout.moduleSpacing)

                HStack(alignment: .top, spacing: 0) {
                    metric(
                        title: "收入",
                        amount: monthIncome,
                        tint: FinFlowColor.income
                    )
                    metricDivider
                    metric(
                        title: "净结余",
                        amount: monthNet,
                        tint: monthNet >= 0 ? FinFlowColor.ink : FinFlowColor.expense
                    )
                    metricDivider
                    savingsRateMetric
                }
                .padding(.top, FinFlowLayout.groupSpacing)
            }
        }
        .accessibilityIdentifier("home.spendingOverview")
    }

    private var deltaLine: some View {
        HStack(spacing: FinFlowLayout.microSpacing) {
            Image(systemName: expenseDelta >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 10, weight: .semibold))
            Text("较上月支出")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            MoneyText(
                amount: expenseDelta,
                sign: .automatic,
                font: FinFlowFont.caption,
                color: expenseDelta > 0 ? FinFlowColor.expense : FinFlowColor.income
            )
        }
        .accessibilityElement(children: .combine)
    }

    private func metric(title: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(title)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            MoneyText(
                amount: amount,
                sign: .none,
                font: FinFlowFont.strong,
                color: tint
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var savingsRateMetric: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text("储蓄率")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            Text(savingsRateLabel)
                .font(FinFlowFont.strong)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var savingsRateLabel: String {
        guard !hideAmounts else { return "•••" }
        guard monthIncome > 0 else { return "—" }
        return FinFlowFormat.percent(savingsRate)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(width: 0.5, height: 34)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }
}
