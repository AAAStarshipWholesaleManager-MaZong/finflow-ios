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
            HStack(spacing: FinFlowLayout.groupSpacing) {
                Image(systemName: account?.icon ?? "wallet.pass")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(caption)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Text(account?.name ?? "选择账户")
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                        .lineLimit(1)
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                Text(account?.type.title ?? "")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineLimit(1)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
            .padding(.horizontal, FinFlowLayout.groupSpacing)
            .padding(.vertical, FinFlowLayout.groupSpacing)
            .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.995, pressedOpacity: 0.8))
        .accessibilityLabel("\(caption)，\(account?.name ?? "未选择")")
        .accessibilityHint("双击选择账户")
    }
}
