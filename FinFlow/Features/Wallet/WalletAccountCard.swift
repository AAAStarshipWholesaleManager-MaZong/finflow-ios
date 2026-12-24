import SwiftUI

// MARK: - Card face

/// Shared card face used by Wallet, account detail and compact pickers. The
/// layout is content-driven: there is no clipped fixed height, no horizontal
/// scroll, and no image is used as a fake card.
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
            : theme.primaryText.opacity(0.72)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: FinFlowLayout.tightSpacing) {
                brandMark
                    .frame(width: 42, height: 42)

                VStack(alignment: .leading, spacing: 2) {
                    Text(account.name)
                        .font(.system(.headline, design: .default, weight: .semibold))
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if showsTypeSubtitle {
                        Text(account.type.title)
                            .font(FinFlowFont.caption)
                            .foregroundStyle(theme.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                HStack(spacing: FinFlowLayout.microSpacing) {
                    Text(account.displayCurrencyCode)
                        .font(.system(.caption2, design: .default, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(theme.secondaryText)
                    trailing
                }
            }

            Text("账户余额")
                .font(.system(.caption2, design: .default, weight: .medium))
                .foregroundStyle(theme.secondaryText)
                .padding(.top, FinFlowLayout.moduleSpacing)

            MoneyText(
                amount: balance,
                sign: .none,
                font: FinFlowFont.amountLarge,
                color: theme.primaryText
            )
            .padding(.top, FinFlowLayout.microSpacing)

            Rectangle()
                .fill(theme.primaryText.opacity(0.16))
                .frame(height: 0.6)
                .padding(.top, FinFlowLayout.moduleSpacing)

            HStack(alignment: .center, spacing: FinFlowLayout.groupSpacing) {
                VStack(alignment: .leading, spacing: 4) {
                    if let note = normalizedNote {
                        Text(note)
                            .font(FinFlowFont.caption.weight(.medium))
                            .foregroundStyle(theme.primaryText)
                            .lineLimit(1)
                    }
                    HStack(spacing: FinFlowLayout.tightSpacing) {
                        if isDefault {
                            Text("默认")
                                .font(.system(.caption2, design: .default, weight: .semibold))
                                .foregroundStyle(theme.primaryText)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(theme.primaryText.opacity(0.12)))
                        }
                        if !account.maskedTail.isEmpty {
                            Text(account.maskedTail)
                                .font(FinFlowFont.caption)
                                .monospacedDigit()
                                .foregroundStyle(theme.secondaryText)
                        }
                    }
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                HStack(spacing: 4) {
                    Image(systemName: account.connectionStatus.symbolName)
                        .font(.system(size: 10, weight: .semibold))
                    Text(account.connectionStatus.title)
                        .font(.system(.caption2, design: .default, weight: .medium))
                }
                .foregroundStyle(statusColor)
                .lineLimit(1)
            }
            .padding(.top, FinFlowLayout.groupSpacing)
        }
        .padding(FinFlowLayout.pageHorizontal)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                    .fill(theme.background)
                RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.10),
                                Color.clear,
                                Color.black.opacity(0.14)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                .strokeBorder(theme.primaryText.opacity(0.08), lineWidth: 0.6)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 8, y: 4)
        .environment(\.finFlowHideAmounts, hideAmounts)
    }

    @ViewBuilder
    private var brandMark: some View {
        let background = theme.primaryText.opacity(0.14)
        let foreground = theme.primaryText
        Circle()
            .fill(background)
            .overlay {
                switch account.type {
                case .alipay:
                    Text("支")
                        .font(.system(size: 19, weight: .semibold, design: .rounded))
                        .foregroundStyle(foreground)
                case .wechat:
                    Image(systemName: "message.fill")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(foreground)
                case .paypal:
                    Text("P")
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(foreground)
                default:
                    Image(systemName: account.icon)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(foreground)
                }
            }
    }

    /// Avoids the "微信钱包 / 微信支付" and "支付宝 / 支付宝" echo: the type is
    /// only shown when the account name does not already say what it is.
    private var showsTypeSubtitle: Bool {
        let name = account.name.lowercased()
        let typeTitle = account.type.title.lowercased()
        if name == typeTitle { return false }
        switch account.type {
        case .wechat: return !name.contains("微信")
        case .alipay: return !name.contains("支付宝")
        case .paypal: return !name.contains("paypal")
        case .debitCard, .bankCard, .creditCard: return !name.contains("卡")
        case .cash: return !name.contains("现金")
        case .investment: return !name.contains("基金") && !name.contains("投资")
        case .custom: return true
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
                    .frame(width: 32, height: 32)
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
