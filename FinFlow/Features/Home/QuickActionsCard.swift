import SwiftUI

struct QuickActionsCard: View {
    let onAddExpense: () -> Void
    let onAddIncome: () -> Void
    let onTransfer: () -> Void
    let onShowWallet: () -> Void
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
                title: "钱包",
                symbol: "wallet.pass",
                tint: FinFlowColor.ink,
                perform: onShowWallet
            )
        }
        .padding(.vertical, FinFlowLayout.microSpacing)
    }

    /// Quiet action row: plain SF Symbols and labels on the page background.
    /// Colour is carried only by the glyph and only where it signals meaning.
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
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(height: 22)

                Text(LocalizedStringKey(title))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.80)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.94))
        .accessibilityLabel(title)
    }
}
