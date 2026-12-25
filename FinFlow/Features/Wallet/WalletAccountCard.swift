import SwiftUI

// MARK: - Card face

/// Shared card face used by Wallet, account detail and connection status.
///
/// Layout follows the supplied financial-card reference: 20 pt inner padding,
/// 24 pt corner radius, 36 pt brand mark at top-left, currency badge at
/// top-right, a 26 pt balance in the card-number slot and a three-column
/// metadata row at the bottom. Only real account data is shown — no fabricated
/// card number, expiry or CVV.
struct WalletCardFace<Trailing: View>: View {
    let account: Account
    let balance: Decimal
    let isDefault: Bool
    let now: Date
    let trailing: Trailing

    @Environment(\.finFlowHideAmounts) private var hideAmounts

    init(
        account: Account,
        balance: Decimal,
        isDefault: Bool,
        now: Date = .now,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.account = account
        self.balance = balance
        self.isDefault = isDefault
        self.now = now
        self.trailing = trailing()
    }

    private var theme: WalletCardTheme {
        WalletCardThemePalette.theme(for: account)
    }

    private var statusColor: Color {
        account.connectionStatus.isConnected
            ? theme.accent
            : theme.primaryText.opacity(0.74)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                brandMark
                    .frame(width: 36, height: 36)

                if let note = normalizedNote {
                    Text(note)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } else if isDefault {
                    defaultBadge
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                currencyBadge
                trailing
            }

            Spacer(minLength: 10)

            Text("账户余额")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(theme.secondaryText)

            MoneyText(
                amount: balance,
                sign: .none,
                font: .system(size: 26, weight: .semibold),
                color: theme.primaryText
            )
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            .padding(.top, 3)

            Spacer(minLength: 12)

            HStack(alignment: .bottom, spacing: 12) {
                metadataColumn(label: "账户", value: account.name)
                    .frame(maxWidth: .infinity, alignment: .leading)
                metadataColumn(label: "类型", value: account.type.title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                statusColumn
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 208, alignment: .topLeading)
        .background { cardBackground }
        .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                .strokeBorder(theme.primaryText.opacity(0.10), lineWidth: 0.6)
        )
        .shadow(color: Color.black.opacity(0.10), radius: 10, y: 5)
        .environment(\.finFlowHideAmounts, hideAmounts)
    }

    private var cardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                .fill(theme.background)

            // Soft card-art rings, clipped by the card's rounded shape.
            Circle()
                .stroke(theme.primaryText.opacity(0.10), lineWidth: 28)
                .frame(width: 210, height: 210)
                .offset(x: 128, y: -96)

            Circle()
                .fill(theme.primaryText.opacity(0.07))
                .frame(width: 170, height: 170)
                .offset(x: 150, y: 76)

            RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.14),
                            Color.clear,
                            Color.black.opacity(0.16)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
    }

    private var currencyBadge: some View {
        Text(account.displayCurrencyCode)
            .font(.system(size: 11, weight: .bold))
            .tracking(0.8)
            .foregroundStyle(theme.primaryText)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule(style: .continuous).fill(theme.primaryText.opacity(0.14)))
    }

    private var defaultBadge: some View {
        Text("默认")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(theme.primaryText)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule(style: .continuous).fill(theme.primaryText.opacity(0.16)))
    }

    private func metadataColumn(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(theme.secondaryText)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var statusColumn: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text("状态")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(theme.secondaryText)
            HStack(spacing: 4) {
                Image(systemName: account.connectionStatus.symbolName)
                    .font(.system(size: 10, weight: .semibold))
                Text(account.connectionStatus.title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(statusColor)
        }
    }

    @ViewBuilder
    private var brandMark: some View {
        let background = theme.primaryText.opacity(0.16)
        let foreground = theme.primaryText
        Circle()
            .fill(background)
            .overlay {
                switch account.type {
                case .alipay:
                    Text("支")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(foreground)
                case .wechat:
                    Image(systemName: "message.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(foreground)
                case .paypal:
                    Text("P")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(foreground)
                default:
                    Image(systemName: account.icon)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(foreground)
                }
            }
    }

    private var normalizedNote: String? {
        let trimmed = account.note.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

extension WalletCardFace where Trailing == EmptyView {
    init(account: Account, balance: Decimal, isDefault: Bool, now: Date = .now) {
        self.init(account: account, balance: balance, isDefault: isDefault, now: now) {
            EmptyView()
        }
    }
}

// MARK: - Interactive Wallet card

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

    var body: some View {
        WalletCardFace(account: account, balance: balance, isDefault: isDefault, now: now) {
            Menu {
                moreMenu
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.primaryText)
                    .frame(width: 30, height: 30)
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
        .accessibilityLabel("\(account.name)，余额 \(FinFlowFormat.money(balance, masked: hideAmounts))")
        .accessibilityIdentifier("wallet.card.\(account.name)")
    }

    private var theme: WalletCardTheme {
        WalletCardThemePalette.theme(for: account)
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
            Label(account.isHidden == true ? "取消隐藏账户" : "隐藏账户", systemImage: "eye.slash")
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
