import SwiftUI

struct BalanceCard: View {
    let totalBalance: Decimal
    let monthIncome: Decimal
    let monthExpense: Decimal
    let monthNet: Decimal
    let assetChange: Decimal
    let accountCount: Int
    let onTap: () -> Void

    private let incomeTint = Color(hex: 0x86EFAC)
    private let expenseTint = Color(hex: 0xFCA5A5)

    var body: some View {
        Button(action: onTap) {
            cardContent
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.985, pressedOpacity: 0.96))
        .accessibilityHint("查看各账户余额")
        .accessibilityIdentifier("home.balanceCard")
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("TOTAL BALANCE")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.35)
                    .foregroundStyle(Color.white.opacity(0.62))

                Spacer(minLength: 8)

                HStack(spacing: 3) {
                    Text("\(accountCount) 个账户")
                        .font(.system(size: 11, weight: .medium))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .bold))
                }
                .foregroundStyle(Color.white.opacity(0.68))
            }

            MoneyText(
                amount: totalBalance,
                sign: .none,
                font: .system(size: 39, weight: .semibold),
                color: .white
            )
            .padding(.top, 12)

            deltaPill
                .padding(.top, 11)

            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(height: 1)
                .padding(.top, 18)

            HStack(alignment: .top, spacing: 0) {
                stat(label: "INCOME", amount: monthIncome, tint: incomeTint)
                statDivider
                stat(label: "EXPENSE", amount: monthExpense, tint: expenseTint)
                statDivider
                stat(label: "NET SAVINGS", amount: monthNet, tint: .white)
            }
            .padding(.top, 15)
        }
        .padding(20)
        .background(
            ZStack {
                LinearGradient(
                    colors: [
                        Color(hex: 0x1D3A75),
                        FinFlowColor.navy,
                        Color(hex: 0x0D1B3E)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                FinFlowColor.brandSecondary.opacity(0.46),
                                FinFlowColor.brand.opacity(0.12),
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
        .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.largeCard, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: FinFlowRadius.largeCard, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.26),
                            Color.white.opacity(0.04),
                            Color.white.opacity(0.11)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
        )
        .shadow(color: Color(hex: 0x0B1B45).opacity(0.24), radius: 24, x: 0, y: 14)
    }

    private var deltaPill: some View {
        HStack(spacing: 5) {
            Image(systemName: assetChange >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 9, weight: .bold))
            Text("较上月")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.70))
            MoneyText(
                amount: assetChange,
                sign: .automatic,
                font: .system(size: 11, weight: .semibold),
                color: deltaTint
            )
        }
        .foregroundStyle(Color.white.opacity(0.70))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(Color.white.opacity(0.10)))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.6)
        )
    }

    private var deltaTint: Color {
        if assetChange > 0 { return incomeTint }
        if assetChange < 0 { return expenseTint }
        return Color.white.opacity(0.86)
    }

    private func stat(label: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold))
                .tracking(0.9)
                .foregroundStyle(Color.white.opacity(0.56))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            MoneyText(
                amount: amount,
                sign: .none,
                font: .system(size: 14.5, weight: .semibold),
                color: tint
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var statDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.12))
            .frame(width: 1, height: 30)
            .padding(.horizontal, 10)
    }
}
