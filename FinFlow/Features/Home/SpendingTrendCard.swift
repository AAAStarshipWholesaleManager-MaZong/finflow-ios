import Charts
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

        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("消费趋势")
                        .font(FinFlowFont.sectionTitle)
                        .foregroundStyle(FinFlowColor.ink)
                    Text(data.range.subtitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(FinFlowColor.textSecondary)
                }

                Spacer(minLength: 8)

                MoneyText(
                    amount: data.total,
                    sign: .none,
                    font: .system(size: 18, weight: .semibold),
                    color: FinFlowColor.ink
                )
                .padding(.top, 1)
            }

            rangePicker

            if data.isEmpty {
                emptyState
            } else {
                chart(for: data)
            }
        }
        .ffCard(radius: FinFlowRadius.card, padding: 18)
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
                        .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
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
        .padding(3)
        .background(Capsule(style: .continuous).fill(FinFlowColor.segmentedTrack))
        .accessibilityElement(children: .contain)
    }

    private func chart(for data: TrendData) -> some View {
        Chart(data.points) { point in
            BarMark(
                x: .value("日期", point.date, unit: .day),
                y: .value("支出", point.plottableAmount)
            )
            .foregroundStyle(
                LinearGradient(
                    colors: [
                        FinFlowColor.brand,
                        FinFlowColor.brand.opacity(0.55)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .cornerRadius(4)
        }
        .chartXScale(domain: data.startDate...data.endDate)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: data.range.axisStride)) { value in
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(FinFlowFormat.axisLabel(for: date, range: data.range))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(FinFlowColor.textTertiary)
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .frame(height: 148)
        .animation(reduceMotion ? nil : FinFlowMotion.value, value: data.points)
        .accessibilityLabel("消费趋势柱状图")
        .accessibilityValue(
            hideAmounts
                ? "金额已隐藏"
                : (data.range == .sevenDays
                    ? "最近 7 天支出合计 \(FinFlowFormat.money(data.total))"
                    : "\(data.range.subtitle)合计 \(FinFlowFormat.money(data.total))")
        )
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "chart.bar")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(FinFlowColor.textTertiary)
            Text("这段时间还没有支出")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(FinFlowColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 148)
    }
}
