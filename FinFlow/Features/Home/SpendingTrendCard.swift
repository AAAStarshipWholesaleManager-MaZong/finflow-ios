import SwiftUI

struct SpendingTrendCard: View {
    let viewModel: HomeViewModel
    let now: Date

    @State private var range: TrendRange = .sevenDays
    @Namespace private var rangeNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let data = viewModel.trend(for: range, now: now)

        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                Text("消费趋势")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                Text(LocalizedStringKey(data.range == .sevenDays ? "近 7 天每天支出" : "按天查看支出节奏"))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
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
        HStack(spacing: 4) {
            ForEach(TrendRange.allCases) { option in
                let isSelected = range == option

                Button {
                    guard range != option else { return }
                    FinFlowHaptics.selection()
                    withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                        range = option
                    }
                } label: {
                    Text(LocalizedStringKey(option.title))
                        .font(FinFlowFont.caption.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? FinFlowColor.onBrand : FinFlowColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background {
                            if isSelected {
                                Capsule(style: .continuous)
                                    .fill(FinFlowColor.brand)
                                    .matchedGeometryEffect(id: "trend.range.selection", in: rangeNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.96))
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(
            FinFlowColor.surfaceMuted,
            in: Capsule(style: .continuous)
        )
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
