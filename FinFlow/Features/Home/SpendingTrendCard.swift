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
                    font: FinFlowFont.strong,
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
        HStack(spacing: FinFlowLayout.moduleSpacing) {
            ForEach(TrendRange.allCases) { option in
                let isSelected = range == option

                Button {
                    guard range != option else { return }
                    FinFlowHaptics.selection()
                    withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                        range = option
                    }
                } label: {
                    VStack(spacing: FinFlowLayout.tightSpacing) {
                        Text(option.title)
                            .font(FinFlowFont.label)
                            .fontWeight(isSelected ? .semibold : .regular)
                            .foregroundStyle(isSelected ? FinFlowColor.ink : FinFlowColor.textSecondary)

                        ZStack {
                            Rectangle()
                                .fill(Color.clear)
                            if isSelected {
                                Rectangle()
                                    .fill(FinFlowColor.brand)
                                    .matchedGeometryEffect(id: "trend.range.selection", in: rangeNamespace)
                            }
                        }
                        .frame(height: 2)
                    }
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.96))
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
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
