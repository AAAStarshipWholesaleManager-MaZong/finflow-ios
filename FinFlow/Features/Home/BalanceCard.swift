import SwiftUI

/// Shared navy hero surface. It deliberately has no stroke or drop shadow so it
/// reads as part of the page's continuous background rather than a bordered card.
private struct HeroSurface<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(FinFlowLayout.pageHorizontal)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(hex: 0x1D3A75),
                            FinFlowColor.navy,
                            Color(hex: 0x0C1838)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    FinFlowColor.brandSecondary.opacity(0.42),
                                    FinFlowColor.brand.opacity(0.10),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 0,
                                endRadius: 175
                            )
                        )
                        .frame(width: 350, height: 350)
                        .offset(x: 112, y: -152)

                    FlowField(lineOpacity: 0.09)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous))
    }
}

/// Personal-assets mode: total balance + month summary stats.
struct BalanceCard: View {
    let totalBalance: Decimal
    let monthIncome: Decimal
    let monthExpense: Decimal
    let monthNet: Decimal
    let assetChange: Decimal
    let accountCount: Int
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            content
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.985, pressedOpacity: 0.96))
        .accessibilityHint("查看各账户余额")
        .accessibilityIdentifier("home.balanceCard")
    }

    private var content: some View {
        HeroSurface {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                    Text("TOTAL BALANCE")
                        .font(FinFlowFont.caption)
                        .tracking(1.35)
                        .foregroundStyle(FinFlowColor.heroTextFaint)

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    HStack(spacing: FinFlowLayout.microSpacing) {
                        Text("\(accountCount) 个账户")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.heroTextMuted)
                }

                MoneyText(
                    amount: totalBalance,
                    sign: .none,
                    font: FinFlowFont.amountLarge,
                    color: .white
                )
                .padding(.top, FinFlowLayout.groupSpacing)

                deltaPill
                    .padding(.top, FinFlowLayout.tightSpacing)

                Rectangle()
                    .fill(FinFlowColor.heroHairline)
                    .frame(height: 1)
                    .padding(.top, FinFlowLayout.moduleSpacing)

                HStack(alignment: .top, spacing: 0) {
                    stat(label: "INCOME", amount: monthIncome, tint: FinFlowColor.heroIncome)
                    statDivider
                    stat(label: "EXPENSE", amount: monthExpense, tint: FinFlowColor.heroExpense)
                    statDivider
                    stat(label: "NET SAVINGS", amount: monthNet, tint: .white)
                }
                .padding(.top, FinFlowLayout.groupSpacing)
            }
        }
    }

    private var deltaPill: some View {
        HStack(spacing: FinFlowLayout.microSpacing) {
            Image(systemName: assetChange >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 9, weight: .bold))
            Text("较上月")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.heroTextMuted)
            MoneyText(
                amount: assetChange,
                sign: .automatic,
                font: FinFlowFont.caption,
                color: deltaTint
            )
        }
        .foregroundStyle(FinFlowColor.heroTextMuted)
        .padding(.horizontal, FinFlowLayout.groupSpacing)
        .padding(.vertical, FinFlowLayout.tightSpacing)
        .background(Capsule(style: .continuous).fill(FinFlowColor.heroPill))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(FinFlowColor.heroPillEdge, lineWidth: 0.6)
        )
    }

    private var deltaTint: Color {
        if assetChange > 0 { return FinFlowColor.heroIncome }
        if assetChange < 0 { return FinFlowColor.heroExpense }
        return .white
    }

    private func stat(label: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(label)
                .font(FinFlowFont.caption)
                .tracking(0.7)
                .foregroundStyle(FinFlowColor.heroTextFaint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            MoneyText(
                amount: amount,
                sign: .none,
                font: FinFlowFont.label,
                color: tint
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var statDivider: some View {
        Rectangle()
            .fill(FinFlowColor.heroHairline)
            .frame(width: 1, height: 34)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }
}

/// Degraded mode used when no personal accounts are configured. It keeps the
/// same navy visual centre but replaces TOTAL BALANCE / account count with an
/// everyday-spending overview and keeps income, expense, net and savings rate.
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
                        .tracking(0.6)
                        .foregroundStyle(FinFlowColor.heroTextMuted)

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    Text(monthTitle)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.heroTextMuted)
                }

                HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                    Text("本月花销")
                        .font(FinFlowFont.title)
                        .foregroundStyle(.white)

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    Text("支出")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.heroTextFaint)
                }
                .padding(.top, FinFlowLayout.groupSpacing)

                MoneyText(
                    amount: monthExpense,
                    sign: .none,
                    font: FinFlowFont.amountLarge,
                    color: .white
                )
                .padding(.top, FinFlowLayout.microSpacing)

                expenseDeltaPill
                    .padding(.top, FinFlowLayout.tightSpacing)

                Rectangle()
                    .fill(FinFlowColor.heroHairline)
                    .frame(height: 1)
                    .padding(.top, FinFlowLayout.moduleSpacing)

                HStack(alignment: .top, spacing: 0) {
                    metric(
                        title: "收入",
                        amount: monthIncome,
                        tint: FinFlowColor.heroIncome
                    )
                    statDivider
                    metric(
                        title: "净结余",
                        amount: monthNet,
                        tint: monthNet >= 0 ? .white : FinFlowColor.heroExpense
                    )
                    statDivider
                    savingsRateMetric
                }
                .padding(.top, FinFlowLayout.groupSpacing)
            }
        }
        .accessibilityIdentifier("home.spendingOverview")
    }

    private var expenseDeltaPill: some View {
        HStack(spacing: FinFlowLayout.microSpacing) {
            Image(systemName: expenseDelta >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 9, weight: .bold))
            Text("较上月支出")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.heroTextMuted)
            MoneyText(
                amount: expenseDelta,
                sign: .automatic,
                font: FinFlowFont.caption,
                color: expenseDelta > 0 ? FinFlowColor.heroExpense : FinFlowColor.heroIncome
            )
        }
        .foregroundStyle(FinFlowColor.heroTextMuted)
        .padding(.horizontal, FinFlowLayout.groupSpacing)
        .padding(.vertical, FinFlowLayout.tightSpacing)
        .background(Capsule(style: .continuous).fill(FinFlowColor.heroPill))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(FinFlowColor.heroPillEdge, lineWidth: 0.6)
        )
    }

    private func metric(title: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(title)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.heroTextFaint)
            MoneyText(
                amount: amount,
                sign: .none,
                font: FinFlowFont.label,
                color: tint
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var savingsRateMetric: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text("储蓄率")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.heroTextFaint)
            Text(savingsRateLabel)
                .font(FinFlowFont.label)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.heroIncome)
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

    private var statDivider: some View {
        Rectangle()
            .fill(FinFlowColor.heroHairline)
            .frame(width: 1, height: 34)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }
}
