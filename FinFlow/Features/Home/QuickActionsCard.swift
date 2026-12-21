import SwiftUI

struct QuickActionsCard: View {
    let onAddExpense: () -> Void
    let onAddIncome: () -> Void
    let onTransfer: () -> Void
    let onShowAll: () -> Void
    /// Transfers need two accounts, so degraded (no-assets) mode hides this action.
    var showsTransfer: Bool = true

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
            if showsTransfer {
                action(
                    title: "转账",
                    symbol: "arrow.left.arrow.right",
                    tint: FinFlowColor.transfer,
                    perform: onTransfer
                )
            }
            action(
                title: "全部账单",
                symbol: "list.bullet.rectangle",
                tint: FinFlowColor.neutralAccent,
                perform: onShowAll
            )
        }
        .padding(.vertical, FinFlowLayout.tightSpacing)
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
            VStack(spacing: FinFlowLayout.tightSpacing) {
                ZStack {
                    Circle().fill(tint.opacity(0.12))
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 44, height: 44)

                Text(title)
                    .font(FinFlowFont.caption)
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
