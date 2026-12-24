import SwiftUI

// MARK: - Entry type switcher

struct EntryTypePicker: View {
    @Binding var kind: TransactionKind
    let onSelect: (TransactionKind) -> Void

    private var selection: Binding<TransactionKind> {
        Binding(
            get: { kind },
            set: { newValue in
                guard newValue != kind else { return }
                onSelect(newValue)
            }
        )
    }

    var body: some View {
        Picker("类型", selection: selection) {
            ForEach(TransactionKind.allCases) { option in
                Text(option.title).tag(option)
            }
        }
        .pickerStyle(.segmented)
        .tint(FinFlowColor.brand)
        .accessibilityIdentifier("entry.typePicker")
    }
}

// MARK: - Category tile

struct CategoryTile: View {
    let category: Category
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: FinFlowLayout.tightSpacing) {
                Image(systemName: category.icon)
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(isSelected ? FinFlowColor.brandInk : FinFlowColor.textSecondary)
                    .frame(height: 22)

                Text(category.name)
                    .font(FinFlowFont.micro)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundStyle(isSelected ? FinFlowColor.ink : FinFlowColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(
                RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                    .fill(isSelected ? FinFlowColor.brand.opacity(0.11) : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous))
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.95))
        .accessibilityLabel(category.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Account menu row

struct AccountMenuRow: View {
    let caption: String
    let account: Account?
    let accounts: [Account]
    @Binding var selection: UUID?

    var body: some View {
        Menu {
            ForEach(accounts) { candidate in
                Button {
                    selection = candidate.id
                    FinFlowHaptics.selection()
                } label: {
                    Label(candidate.name, systemImage: candidate.icon)
                }
            }
        } label: {
            if let account {
                let theme = WalletCardThemePalette.theme(for: account)
                HStack(spacing: FinFlowLayout.groupSpacing) {
                    Image(systemName: account.type.symbolName)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(theme.primaryText)
                        .frame(width: 24)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(caption)
                            .font(FinFlowFont.caption)
                            .foregroundStyle(theme.secondaryText)
                        Text(account.name)
                            .font(FinFlowFont.label)
                            .foregroundStyle(theme.primaryText)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(account.type.title) · \(account.displayCurrencyCode)")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(theme.secondaryText)
                            .lineLimit(1)
                    }

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    Text(account.maskedTail)
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(theme.secondaryText)
                }
                .padding(FinFlowLayout.groupSpacing)
                .background(
                    theme.background,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(theme.primaryText.opacity(0.08), lineWidth: 0.6)
                )
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                HStack(spacing: FinFlowLayout.groupSpacing) {
                    Image(systemName: "wallet.pass")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(caption)
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                        Text("选择账户")
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.ink)
                    }
                    Spacer(minLength: FinFlowLayout.tightSpacing)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(FinFlowColor.textTertiary)
                }
                .padding(FinFlowLayout.groupSpacing)
                .background(
                    FinFlowColor.surfaceMuted,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.995, pressedOpacity: 0.8))
        .accessibilityLabel("\(caption)，\(account?.name ?? "未选择")")
        .accessibilityHint("双击选择账户")
    }
}
