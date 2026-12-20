import SwiftUI

// MARK: - Entry type switcher

struct EntryTypePicker: View {
    @Binding var kind: TransactionKind
    let namespace: Namespace.ID
    let onSelect: (TransactionKind) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(TransactionKind.allCases) { option in
                let isSelected = kind == option

                Button {
                    onSelect(option)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: option.symbolName)
                            .font(.system(size: 11, weight: .semibold))
                        Text(option.title)
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isSelected ? FinFlowColor.background : FinFlowColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background {
                        if isSelected {
                            Capsule(style: .continuous)
                                .fill(FinFlowColor.ink)
                                .matchedGeometryEffect(id: "entry.type.selection", in: namespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .ffGlass(in: Capsule(style: .continuous), interactive: true)
    }
}

// MARK: - Category tile

struct CategoryTile: View {
    let category: Category
    let isSelected: Bool
    let onSelect: () -> Void

    private var tint: Color {
        Color(hexString: category.colorHex)
    }

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 7) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(isSelected ? 0.20 : 0.10))
                    Image(systemName: category.icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 42, height: 42)

                Text(category.name)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? FinFlowColor.ink : FinFlowColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.80)
            }
            .frame(width: 68)
            .padding(.vertical, 8)
            .background {
                RoundedRectangle(cornerRadius: FinFlowRadius.tile, style: .continuous)
                    .fill(isSelected ? FinFlowColor.brand.opacity(0.10) : FinFlowColor.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: FinFlowRadius.tile, style: .continuous)
                            .strokeBorder(
                                isSelected
                                    ? FinFlowColor.brand.opacity(0.55)
                                    : FinFlowColor.hairline.opacity(0.85),
                                lineWidth: isSelected ? 1.2 : 0.8
                            )
                    )
            }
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
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(hexString: account?.colorHex ?? "#94A3B8").opacity(0.12))
                    Image(systemName: account?.icon ?? "wallet.pass.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(hexString: account?.colorHex ?? "#94A3B8"))
                }
                .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(caption)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(FinFlowColor.textTertiary)
                    Text(account?.name ?? "选择账户")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(FinFlowColor.ink)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(account?.type.title ?? "")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineLimit(1)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.995, pressedOpacity: 0.8))
        .accessibilityLabel("\(caption)，\(account?.name ?? "未选择")")
        .accessibilityHint("双击选择账户")
    }
}
