import SwiftUI

// MARK: - Interactive Wallet card

/// Interactive wrapper around the composable card face. The card always keeps
/// its 1.585:1 ratio, is shown in full in the vertical list and never uses a
/// clipped fixed height. Long-press opens reorder/delete actions; the trailing
/// ellipsis exposes the full account menu.
struct WalletAccountCard: View {
    @Environment(\.finFlowHideAmounts) private var hideAmounts

    let account: Account
    let balance: Decimal
    let isDefault: Bool
    let now: Date
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onTap: () -> Void
    let onEdit: () -> Void
    let onSync: () -> Void
    let onToggleHidden: () -> Void
    let onSetDefault: () -> Void
    let onConnection: () -> Void
    let onTransactions: () -> Void
    let onDelete: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void

    private var presentation: BankCardPresentation {
        BankCardPresentation(account: account, balance: balance, isDefault: isDefault)
    }

    private var theme: CardThemeID { presentation.theme }

    var body: some View {
        BankCardView(presentation: presentation) {
            Menu {
                moreMenu
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.primaryText)
                    .frame(width: 28, height: 28)
                    .background(
                        Circle().fill(theme.overlayFill)
                    )
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(account.name) 更多操作")
            .accessibilityIdentifier("wallet.more.\(account.name)")
        }
        .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous))
        .onTapGesture {
            FinFlowHaptics.selection()
            onTap()
        }
        .contextMenu {
            reorderMenu
            Divider()
            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("删除账户", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier("wallet.card.\(account.name)")
        .environment(\.finFlowHideAmounts, hideAmounts)
    }

    private var accessibilityLabel: String {
        var parts = [account.name]
        if let tail = presentation.maskedTail {
            parts.append("卡号 \(tail)")
        }
        parts.append("余额 \(FinFlowFormat.money(balance, masked: hideAmounts))")
        parts.append(presentation.accessibilitySummary)
        return parts.joined(separator: "，")
    }

    @ViewBuilder
    private var moreMenu: some View {
        Button {
            onEdit()
        } label: {
            Label("编辑账户", systemImage: "pencil")
        }
        Button {
            onSync()
        } label: {
            Label("立即同步", systemImage: "arrow.clockwise")
        }
        Button {
            onSetDefault()
        } label: {
            Label("设为默认账户", systemImage: "star")
        }
        Button {
            onToggleHidden()
        } label: {
            Label(LocalizedStringKey(account.isHidden == true ? "取消隐藏账户" : "隐藏账户"), systemImage: "eye.slash")
        }
        Button {
            onTransactions()
        } label: {
            Label("交易明细", systemImage: "list.bullet.rectangle")
        }
        Button {
            onConnection()
        } label: {
            Label("连接状态", systemImage: "link")
        }
        Button {
            onEdit()
        } label: {
            Label("更换卡面与卡组织", systemImage: "rectangle.on.rectangle")
        }
        Divider()
        Button(role: .destructive) {
            onDelete()
        } label: {
            Label("删除账户", systemImage: "trash")
        }
    }

    @ViewBuilder
    private var reorderMenu: some View {
        Button {
            onMoveUp()
        } label: {
            Label("上移", systemImage: "arrow.up")
        }
        .disabled(!canMoveUp)

        Button {
            onMoveDown()
        } label: {
            Label("下移", systemImage: "arrow.down")
        }
        .disabled(!canMoveDown)
    }
}
