import SwiftUI

struct QuickActionsCard: View {
    let onAddExpense: () -> Void
    let onAddIncome: () -> Void
    let onTransfer: () -> Void
    let onShowAll: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            action(
                title: "记支出",
                symbol: "arrow.up.right",
                tint: FinFlowColor.expense,
                perform: onAddExpense
            )
            action(
                title: "记收入",
                symbol: "arrow.down.left",
                tint: FinFlowColor.income,
                perform: onAddIncome
            )
            action(
                title: "转账",
                symbol: "arrow.left.arrow.right",
                tint: FinFlowColor.transfer,
                perform: onTransfer
            )
            action(
                title: "全部账单",
                symbol: "list.bullet.rectangle",
                tint: FinFlowColor.neutralAccent,
                perform: onShowAll
            )
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 6)
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(FinFlowColor.hairline.opacity(0.70), lineWidth: 0.8)
        )
        .shadow(color: FinFlowColor.cardShadow, radius: 16, x: 0, y: 8)
    }

    private func action(
        title: String,
        symbol: String,
        tint: Color,
        perform: @escaping () -> Void
    ) -> some View {
        Button {
            FinFlowHaptics.selection()
            perform()
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle().fill(tint.opacity(0.12))
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 44, height: 44)

                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FinFlowColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.80)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.94))
        .accessibilityLabel(title)
    }
}
