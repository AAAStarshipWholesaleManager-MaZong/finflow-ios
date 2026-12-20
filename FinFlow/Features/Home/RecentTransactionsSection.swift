import SwiftUI

struct RecentTransactionsSection: View {
    let entries: [LedgerEntry]
    let now: Date
    let onSelect: (LedgerEntry) -> Void
    let onShowAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if entries.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    ForEach(entries) { entry in
                        Button {
                            FinFlowHaptics.selection()
                            onSelect(entry)
                        } label: {
                            LedgerRow(entry: entry, now: now)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(FFPressableStyle(pressedScale: 0.995, pressedOpacity: 0.72))
                        .accessibilityHint("查看详情")

                        if entry.id != entries.last?.id {
                            Rectangle()
                                .fill(FinFlowColor.hairline)
                                .frame(height: 0.8)
                                .padding(.leading, 68)
                        }
                    }
                }
                .background(
                    FinFlowColor.surface,
                    in: RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                        .strokeBorder(FinFlowColor.hairline.opacity(0.78), lineWidth: 0.8)
                )
                .shadow(color: FinFlowColor.cardShadow, radius: 18, x: 0, y: 8)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("最近交易")
                .font(FinFlowFont.sectionTitle)
                .foregroundStyle(FinFlowColor.ink)

            Spacer()

            Button(action: onShowAll) {
                HStack(spacing: 2) {
                    Text("全部")
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                }
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(FinFlowColor.brandInk)
                .frame(minHeight: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.95))
            .accessibilityLabel("查看全部账单")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(FinFlowColor.textTertiary)
            Text("还没有账单")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(FinFlowColor.ink)
            Text("点击下方 + 记录第一笔收支。")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(FinFlowColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                .strokeBorder(FinFlowColor.hairline.opacity(0.78), lineWidth: 0.8)
        )
    }
}
