import SwiftUI

/// Continuous list section: rows sit directly on the page background and are
/// divided by hairlines, not wrapped in a separate white card.
struct RecentTransactionsSection: View {
    let entries: [LedgerEntry]
    let now: Date
    let onSelect: (LedgerEntry) -> Void
    let onShowAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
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
                                .padding(.vertical, FinFlowLayout.groupSpacing)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(FFPressableStyle(pressedScale: 0.995, pressedOpacity: 0.72))
                        .accessibilityHint("查看详情")

                        if entry.id != entries.last?.id {
                            Rectangle()
                                .fill(FinFlowColor.hairline)
                                .frame(height: 0.5)
                                .padding(.leading, FinFlowLayout.rowIconSize + FinFlowLayout.groupSpacing)
                        }
                    }
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("最近交易")
                .font(FinFlowFont.title)
                .foregroundStyle(FinFlowColor.ink)

            Spacer()

            Button(action: onShowAll) {
                HStack(spacing: FinFlowLayout.microSpacing) {
                    Text("全部")
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                }
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.brandInk)
                .frame(minHeight: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.95))
            .accessibilityLabel("查看全部账单")
        }
    }

    private var emptyState: some View {
        VStack(spacing: FinFlowLayout.groupSpacing) {
            Image(systemName: "tray")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(FinFlowColor.textTertiary)
            Text("还没有账单")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
            Text("点击下方 + 记录第一笔收支。")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, FinFlowLayout.moduleSpacing)
    }
}
