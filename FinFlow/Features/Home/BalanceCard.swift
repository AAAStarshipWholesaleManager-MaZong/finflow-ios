import SwiftUI

/// The Home balance/overview card. It is deliberately a card now: a deep warm
/// charcoal surface with an ivory hairline, never pure black and never a stack
/// of nested containers. Content is padded so the rounded clip never cuts text.
private struct HomeCardSurface<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(FinFlowLayout.pageHorizontal)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [FinFlowColor.heroCardTop, FinFlowColor.heroCardBottom],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.08),
                                    Color.clear,
                                    Color.black.opacity(0.18)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                        .strokeBorder(FinFlowColor.heroCardInk.opacity(0.10), lineWidth: 0.7)
                }
            }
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
        HomeCardSurface {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                    Text("总资产")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.heroCardSecondary)

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    HStack(spacing: FinFlowLayout.microSpacing) {
                        Text("\(accountCount) 个账户")
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.heroCardSecondary)
                    .minimumScaleFactor(0.8)
                }

                MoneyText(
                    amount: totalBalance,
                    sign: .none,
                    font: .system(.largeTitle, design: .default, weight: .semibold),
                    color: FinFlowColor.heroCardInk
                )
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .padding(.top, FinFlowLayout.tightSpacing)

                deltaLine
                    .padding(.top, FinFlowLayout.tightSpacing)

                Rectangle()
                    .fill(FinFlowColor.heroCardInk.opacity(0.14))
                    .frame(height: 0.7)
                    .padding(.top, FinFlowLayout.moduleSpacing)

                HStack(alignment: .top, spacing: 0) {
                    metric(title: "收入", amount: monthIncome, tint: FinFlowColor.heroCardIncome)
                    metricDivider
                    metric(title: "支出", amount: monthExpense, tint: FinFlowColor.heroCardExpense)
                    metricDivider
                    metric(
                        title: "净结余",
                        amount: monthNet,
                        tint: monthNet >= 0 ? FinFlowColor.heroCardInk : FinFlowColor.heroCardExpense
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
                .foregroundStyle(FinFlowColor.heroCardSecondary)
            MoneyText(
                amount: assetChange,
                sign: .automatic,
                font: FinFlowFont.caption,
                color: deltaTint
            )
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .combine)
    }

    private var deltaTint: Color {
        if assetChange > 0 { return FinFlowColor.heroCardIncome }
        if assetChange < 0 { return FinFlowColor.heroCardExpense }
        return FinFlowColor.heroCardSecondary
    }

    private var savingsLine: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text("本月储蓄率")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.heroCardSecondary)
                Spacer()
                Text(savingsRateLabel)
                    .font(FinFlowFont.label)
                    .monospacedDigit()
                    .foregroundStyle(FinFlowColor.heroCardInk)
            }

            GeometryReader { proxy in
                let width = max(proxy.size.width, 1)
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(FinFlowColor.heroCardInk.opacity(0.14))
                    Capsule(style: .continuous)
                        .fill(FinFlowColor.heroCardAccent)
                        .frame(width: max(5, width * savingsProgress))
                }
            }
            .frame(height: 5)
            .opacity(hideAmounts ? 0.4 : 1)
            .accessibilityHidden(true)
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
                .foregroundStyle(FinFlowColor.heroCardSecondary)
            MoneyText(
                amount: amount,
                sign: .none,
                font: FinFlowFont.strong,
                color: tint
            )
            .lineLimit(1)
            .minimumScaleFactor(0.55)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(FinFlowColor.heroCardInk.opacity(0.14))
            .frame(width: 0.5, height: 34)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }
}

/// Degraded mode used when no personal accounts are configured. It uses the
/// same warm-charcoal card and ivory typography, replacing total assets with
/// month spending while preserving income, net and savings rate.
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
        HomeCardSurface {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text("本月日常花销概览")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.heroCardSecondary)
                    Spacer(minLength: FinFlowLayout.tightSpacing)
                    Text(monthTitle)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.heroCardSecondary)
                }

                HStack(alignment: .firstTextBaseline) {
                    Text("本月花销")
                        .font(FinFlowFont.title)
                        .foregroundStyle(FinFlowColor.heroCardInk)
                    Spacer(minLength: FinFlowLayout.tightSpacing)
                    Text("支出")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.heroCardSecondary)
                }
                .padding(.top, FinFlowLayout.groupSpacing)

                MoneyText(
                    amount: monthExpense,
                    sign: .none,
                    font: .system(.largeTitle, design: .default, weight: .semibold),
                    color: FinFlowColor.heroCardInk
                )
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .padding(.top, FinFlowLayout.microSpacing)

                deltaLine
                    .padding(.top, FinFlowLayout.tightSpacing)

                Rectangle()
                    .fill(FinFlowColor.heroCardInk.opacity(0.14))
                    .frame(height: 0.7)
                    .padding(.top, FinFlowLayout.moduleSpacing)

                HStack(alignment: .top, spacing: 0) {
                    metric(
                        title: "收入",
                        amount: monthIncome,
                        tint: FinFlowColor.heroCardIncome
                    )
                    metricDivider
                    metric(
                        title: "净结余",
                        amount: monthNet,
                        tint: monthNet >= 0 ? FinFlowColor.heroCardInk : FinFlowColor.heroCardExpense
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
            Image(systemName: expenseDelta > 0 ? "arrow.up.right" : expenseDelta < 0 ? "arrow.down.right" : "minus")
                .font(.system(size: 10, weight: .semibold))
            Text(expenseDelta > 0 ? "比上月多" : expenseDelta < 0 ? "比上月少" : "与上月持平")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.heroCardSecondary)
            MoneyText(
                amount: abs(expenseDelta),
                sign: .none,
                font: FinFlowFont.caption,
                color: expenseDelta > 0 ? FinFlowColor.heroCardExpense : FinFlowColor.heroCardIncome
            )
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
        .foregroundStyle(FinFlowColor.heroCardSecondary)
        .accessibilityElement(children: .combine)
    }

    private func metric(title: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(title)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.heroCardSecondary)
            MoneyText(
                amount: amount,
                sign: .none,
                font: FinFlowFont.strong,
                color: tint
            )
            .lineLimit(1)
            .minimumScaleFactor(0.55)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var savingsRateMetric: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text("储蓄率")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.heroCardSecondary)
            Text(savingsRateLabel)
                .font(FinFlowFont.strong)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.heroCardInk)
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
            .fill(FinFlowColor.heroCardInk.opacity(0.14))
            .frame(width: 0.5, height: 34)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }
}
