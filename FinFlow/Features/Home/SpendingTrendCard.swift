import SwiftUI

struct SpendingTrendCard: View {
    let viewModel: HomeViewModel
    let now: Date

    @State private var range: TrendRange = .sevenDays
    @Namespace private var rangeNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.finFlowHideAmounts) private var hideAmounts

    var body: some View {
        let data = viewModel.trend(for: range, now: now)

        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(alignment: .top, spacing: FinFlowLayout.groupSpacing) {
                VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                    Text("消费趋势")
                        .font(FinFlowFont.title)
                        .foregroundStyle(FinFlowColor.ink)
                    Text(data.range.subtitle)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                MoneyText(
                    amount: data.total,
                    sign: .none,
                    font: FinFlowFont.label,
                    color: FinFlowColor.ink
                )
            }

            rangePicker

            if data.isEmpty {
                emptyState
            } else {
                chart(for: data)
            }
        }
    }

    private var rangePicker: some View {
        HStack(spacing: 3) {
            ForEach(TrendRange.allCases) { option in
                let isSelected = range == option

                Button {
                    guard range != option else { return }
                    FinFlowHaptics.selection()
                    withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                        range = option
                    }
                } label: {
                    Text(option.title)
                        .font(FinFlowFont.caption)
                        .fontWeight(isSelected ? .semibold : .medium)
                        .foregroundStyle(isSelected ? FinFlowColor.ink : FinFlowColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background {
                            if isSelected {
                                Capsule(style: .continuous)
                                    .fill(FinFlowColor.segmentedThumb)
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .strokeBorder(FinFlowColor.hairline.opacity(0.8), lineWidth: 0.6)
                                    )
                                    .shadow(color: Color.black.opacity(0.06), radius: 5, x: 0, y: 2)
                                    .matchedGeometryEffect(id: "trend.range.selection", in: rangeNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(FinFlowLayout.microSpacing)
        .background(Capsule(style: .continuous).fill(FinFlowColor.segmentedTrack))
        .accessibilityElement(children: .contain)
    }

    private func chart(for data: TrendData) -> some View {
        FFScrubTrendChart(data: data)
    }

    private var emptyState: some View {
        VStack(spacing: FinFlowLayout.tightSpacing) {
            Image(systemName: "chart.bar")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(FinFlowColor.textTertiary)
            Text("这段时间还没有支出")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 148)
    }
}
