import Charts
import SwiftUI

/// Bar chart with a magnetic scrub cursor. Dragging across the plot snaps to the
/// nearest data point; the readout rolls to that day's amount with animated
/// numeric digits. Used on Home and in the Statistics hub.
struct FFScrubTrendChart: View {
    let data: TrendData
    var chartHeight: CGFloat = 148

    @State private var selectedDate: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.finFlowHideAmounts) private var hideAmounts

    private var selectedPoint: TrendPoint? {
        guard let selectedDate else { return nil }
        return data.points.min {
            abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate))
        }
    }

    private var readoutAmount: Decimal {
        selectedPoint?.amount ?? data.total
    }

    private func isHighlighted(_ point: TrendPoint) -> Bool {
        guard let selectedPoint else { return true }
        return point.date == selectedPoint.date
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                Text(selectedPoint.map { FinFlowFormat.dayTitle($0.date) } ?? "合计")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(selectedPoint == nil ? FinFlowColor.textSecondary : FinFlowColor.ink)
                    .contentTransition(.opacity)

                Spacer(minLength: FinFlowLayout.tightSpacing)

                MoneyText(
                    amount: readoutAmount,
                    sign: .none,
                    font: FinFlowFont.strong,
                    color: FinFlowColor.ink
                )
            }

            chart
        }
        .accessibilityElement(children: .contain)
    }

    private var chart: some View {
        Chart {
            ForEach(data.points) { point in
                BarMark(
                    x: .value("日期", point.date, unit: .day),
                    y: .value("支出", point.plottableAmount),
                    width: .fixed(12)
                )
                .foregroundStyle(FinFlowColor.chartExpense)
                .cornerRadius(3)
                .opacity(isHighlighted(point) ? 1 : 0.30)
            }

            if let selectedPoint {
                RuleMark(x: .value("选中", selectedPoint.date, unit: .day))
                    .foregroundStyle(FinFlowColor.textTertiary.opacity(0.7))
                    .lineStyle(StrokeStyle(lineWidth: 0.75, dash: [3, 3]))

                PointMark(
                    x: .value("选中日期", selectedPoint.date, unit: .day),
                    y: .value("选中金额", selectedPoint.plottableAmount)
                )
                .symbolSize(64)
                .foregroundStyle(FinFlowColor.chartExpense)
            }
        }
        .chartXScale(domain: data.startDate...data.endDate)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: data.range.axisStride)) { value in
                AxisGridLine().foregroundStyle(FinFlowColor.hairline.opacity(0.55))
                AxisTick().foregroundStyle(FinFlowColor.hairline)
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(FinFlowFormat.axisLabel(for: date, range: data.range))
                            .font(FinFlowFont.micro)
                            .foregroundStyle(FinFlowColor.textTertiary)
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .frame(height: chartHeight)
        .padding(.top, FinFlowLayout.microSpacing)
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                // Let vertical swipes through to the enclosing
                                // ScrollView; only horizontal drags scrub the
                                // chart so the chart never traps page scrolling.
                                guard abs(value.translation.width) >= abs(value.translation.height) else { return }
                                guard let plotFrame = proxy.plotFrame else { return }
                                let frame = geo[plotFrame]
                                let x = value.location.x - frame.origin.x
                                guard x >= 0, x <= frame.width else { return }
                                guard let date: Date = proxy.value(atX: x) else { return }
                                guard let nearest = data.points.min(by: {
                                    abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
                                }) else { return }

                                if nearest.date != selectedDate {
                                    if !reduceMotion {
                                        FinFlowHaptics.selection()
                                    }
                                    withAnimation(reduceMotion ? nil : FinFlowMotion.value) {
                                        selectedDate = nearest.date
                                    }
                                }
                            }
                    )
            }
        }
        .animation(reduceMotion ? nil : FinFlowMotion.value, value: data.points)
        .accessibilityLabel("消费趋势柱状图")
        .accessibilityValue(
            hideAmounts
                ? "金额已隐藏"
                : (data.range == .sevenDays
                    ? "最近 7 天支出合计 \(FinFlowFormat.money(data.total))"
                    : "\(data.range.subtitle)合计 \(FinFlowFormat.money(data.total))")
        )
        .accessibilityHint("在图表上左右拖动可吸附到每天的支出金额")
    }
}
