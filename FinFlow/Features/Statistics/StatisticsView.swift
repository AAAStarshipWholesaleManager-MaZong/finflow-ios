import Charts
import SwiftData
import SwiftUI

private struct ChartSlice: Identifiable {
    let id: String
    let name: String
    let icon: String
    let colorHex: String
    let amount: Decimal
    let share: Double
}

private struct InsightRow: Identifiable {
    let id: String
    let symbol: String
    let title: String
    let value: String
    let detail: String
    let tint: Color
}

/// Phase 3 statistics hub: monthly overview, category donut, magnetic scrub
/// trend, six-month income/expense comparison, an elastic insights drawer and
/// a dedicated monthly report sheet.
struct StatisticsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]

    @State private var anchorMonth = Date()
    @State private var now = Date()
    @State private var drawerExpanded = false
    @State private var showReport = false

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowBackground()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                            monthNavigator
                                .ffStaggeredAppear(0)

                            summaryCard
                                .ffCard(radius: FinFlowRadius.card, padding: 18)
                                .ffStaggeredAppear(1)

                            categorySection
                                .ffCard(radius: FinFlowRadius.card, padding: 18)
                                .ffStaggeredAppear(2)

                            trendSection
                                .ffStaggeredAppear(3)

                            comparisonSection
                                .ffStaggeredAppear(4)

                            annualSection
                                .ffStaggeredAppear(5)

                            insightDrawer
                                .id("statistics.insightSection")
                                .ffStaggeredAppear(6)

                            privacyFootnote
                                .ffStaggeredAppear(7)
                        }
                        .padding(.horizontal, FinFlowLayout.pageHorizontal)
                        .padding(.top, FinFlowLayout.tightSpacing)
                        .padding(.bottom, FinFlowLayout.moduleSpacing)
                    }
                    .scrollIndicators(.hidden)
                    .ffBottomNavigationClearance()
                    .task {
                        #if DEBUG
                        if ProcessInfo.processInfo.environment["FINFLOW_DEBUG_STATISTICS_SCROLL_INSIGHTS"] == "1" {
                            try? await Task.sleep(nanoseconds: 400_000_000)
                            withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                                proxy.scrollTo("statistics.insightSection", anchor: .top)
                            }
                        }
                        #endif
                    }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                header
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showReport) {
            MonthlyReportSheet(monthAnchor: anchorMonth)
        }
        .onAppear {
            now = .now
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.environment["FINFLOW_DEBUG_STATISTICS_DRAWER"] == "1" {
                drawerExpanded = true
            }
            if ProcessInfo.processInfo.environment["FINFLOW_DEBUG_STATISTICS_REPORT"] == "1" {
                try? await Task.sleep(nanoseconds: 250_000_000)
                showReport = true
            }
            #endif
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: FinFlowLayout.groupSpacing) {
            VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                Text("统计")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                    .accessibilityIdentifier("statistics.title")

                Text("看懂每一笔钱的去向")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)

            Button {
                FinFlowHaptics.selection()
                showReport = true
            } label: {
                HStack(spacing: FinFlowLayout.microSpacing) {
                    Image(systemName: "doc.text")
                        .font(.system(size: 12, weight: .medium))
                    Text("月报")
                        .font(FinFlowFont.caption)
                        .fontWeight(.semibold)
                }
                .foregroundStyle(FinFlowColor.ink)
                .frame(minHeight: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.94))
            .accessibilityLabel("查看月度报告")
            .accessibilityIdentifier("statistics.openReport")
        }
        .padding(.horizontal, FinFlowLayout.pageHorizontal)
        .padding(.top, FinFlowLayout.microSpacing)
        .padding(.bottom, FinFlowLayout.tightSpacing)
        .background(FinFlowColor.background.ignoresSafeArea(edges: .top))
    }

    // MARK: Month navigator

    private var monthNavigator: some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.90))
            .accessibilityLabel("上个月")
            .accessibilityIdentifier("statistics.previousMonth")

            Text(FinFlowFormat.monthYearTitle(anchorMonth, calendar: calendar))
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.ink)
                .frame(minWidth: 104)
                .accessibilityIdentifier("statistics.monthTitle")

            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.90))
            .accessibilityLabel("下个月")
            .accessibilityIdentifier("statistics.nextMonth")

            Spacer(minLength: FinFlowLayout.tightSpacing)

            if !calendar.isDate(anchorMonth, equalTo: now, toGranularity: .month) {
                Button {
                    FinFlowHaptics.selection()
                    withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                        anchorMonth = now
                    }
                } label: {
                    Text("回到本月")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.brandInk)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.94))
            }
        }
    }

    // MARK: Monthly summary

    private var summaryCard: some View {
        let summary = monthSummary
        let previous = previousMonthSummary
        let delta = summary.expense - previous.expense

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(FinFlowFormat.monthTitle(anchorMonth, calendar: calendar))支出")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)

                Spacer(minLength: FinFlowLayout.tightSpacing)

                Text("本月")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            MoneyText(
                amount: summary.expense,
                sign: .none,
                font: FinFlowFont.amountHero,
                color: FinFlowColor.ink
            )
            .accessibilityIdentifier("statistics.monthExpense")

            HStack(spacing: FinFlowLayout.tightSpacing) {
                HStack(spacing: FinFlowLayout.microSpacing) {
                    Image(systemName: delta > 0 ? "arrow.up.right" : delta < 0 ? "arrow.down.right" : "minus")
                        .font(.system(size: 9, weight: .semibold))
                    Text(momExpenseLabel(delta: delta, previousExpense: previous.expense))
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .foregroundStyle(momExpenseTint(delta: delta, previousExpense: previous.expense))

                Spacer(minLength: FinFlowLayout.tightSpacing)

                Text("储蓄率 \(summary.income > 0 ? FinFlowFormat.percent(summary.savingsRate) : "—")")
                    .font(FinFlowFont.caption)
                    .monospacedDigit()
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineLimit(1)
            }

            FinFlowDivider()
                .padding(.top, FinFlowLayout.microSpacing)

            HStack(alignment: .top, spacing: 0) {
                summaryMetric(label: "收入", amount: summary.income, tint: FinFlowColor.income)
                summaryDivider
                summaryMetric(label: "净结余", amount: summary.net, tint: summary.net >= 0 ? FinFlowColor.ink : FinFlowColor.expense)
                summaryDivider
                VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                    Text("日均支出")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    MoneyText(
                        amount: dailyAverageExpense,
                        sign: .none,
                        font: FinFlowFont.strong,
                        color: FinFlowColor.ink
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, FinFlowLayout.microSpacing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("statistics.monthlySummary")
    }

    private func summaryMetric(label: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(label)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            MoneyText(amount: amount, sign: .none, font: FinFlowFont.strong, color: tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summaryDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(width: 0.5, height: 30)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }

    /// Spending less than last month is a positive signal, so the phrasing is
    /// "比上月少 ¥…" rather than a negative amount that reads like a loss.
    private func momExpenseLabel(delta: Decimal, previousExpense: Decimal) -> String {
        guard previousExpense > 0 else { return "上月没有支出记录" }
        if delta > 0 { return "比上月多 \(FinFlowFormat.money(delta))" }
        if delta < 0 { return "比上月少 \(FinFlowFormat.money(-delta))" }
        return "与上月持平"
    }

    private func momExpenseTint(delta: Decimal, previousExpense: Decimal) -> Color {
        guard previousExpense > 0 else { return FinFlowColor.textSecondary }
        if delta > 0 { return FinFlowColor.expense }
        if delta < 0 { return FinFlowColor.income }
        return FinFlowColor.textSecondary
    }

    private var dailyAverageExpense: Decimal {
        let expense = monthSummary.expense
        guard expense > 0 else { return 0 }
        let days: Int
        if calendar.isDate(anchorMonth, equalTo: now, toGranularity: .month) {
            days = max(calendar.component(.day, from: now), 1)
        } else {
            days = max(calendar.range(of: .day, in: .month, for: anchorMonth)?.count ?? 1, 1)
        }
        return expense / Decimal(days)
    }

    // MARK: Category donut

    private var categorySection: some View {
        let slices = displaySlices

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            sectionHeader(title: "支出分类", subtitle: "按分类占比")

            if slices.isEmpty {
                VStack(spacing: FinFlowLayout.tightSpacing) {
                    Image(systemName: "chart.pie")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(FinFlowColor.textTertiary)
                    Text("这个月还没有支出记录")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Text("记录支出后，这里会按分类展示占比。")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, FinFlowSpacing.lg)
            } else {
                ZStack {
                    Chart(slices) { slice in
                        SectorMark(
                            angle: .value("金额", doubleValue(slice.amount)),
                            innerRadius: .ratio(0.68),
                            angularInset: 1.2
                        )
                        .cornerRadius(2)
                        .foregroundStyle(sliceColor(slice))
                    }
                    .chartLegend(.hidden)
                    .frame(height: 180)

                    if let top = slices.first {
                        VStack(spacing: FinFlowLayout.microSpacing) {
                            Text(top.name)
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: 104)
                            Text(FinFlowFormat.percent(top.share, fractionDigits: 0))
                                .font(.system(.title3, design: .default, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(FinFlowColor.ink)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("statistics.categoryChart")

                VStack(spacing: 0) {
                    ForEach(slices.indices, id: \.self) { index in
                        let slice = slices[index]
                        HStack(spacing: FinFlowLayout.groupSpacing) {
                            Circle()
                                .fill(FinFlowColor.chartColor(at: index))
                                .frame(width: 7, height: 7)

                            Text(slice.name)
                                .font(FinFlowFont.label)
                                .foregroundStyle(FinFlowColor.ink)
                                .lineLimit(1)

                            Text(FinFlowFormat.percent(slice.share, fractionDigits: 0))
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textTertiary)

                            Spacer(minLength: FinFlowLayout.tightSpacing)

                            MoneyText(
                                amount: slice.amount,
                                sign: .none,
                                font: FinFlowFont.strong,
                                color: FinFlowColor.ink
                            )
                        }
                        .padding(.vertical, FinFlowLayout.groupSpacing)
                        .ffStaggeredAppear(min(index, 8))

                        if slice.id != slices.last?.id {
                            FinFlowDivider()
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sliceColor(_ slice: ChartSlice) -> Color {
        guard let index = displaySlices.firstIndex(where: { $0.id == slice.id }) else {
            return FinFlowColor.chartColor(at: 0)
        }
        return FinFlowColor.chartColor(at: index)
    }

    // MARK: Trend

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            sectionHeader(title: "每日支出趋势", subtitle: "在图表上滑动，游标会吸附到最近一天")
            FFScrubTrendChart(data: monthTrend)
        }
    }

    // MARK: Six month comparison

    private var comparisonSection: some View {
        let totals = monthlyTotals

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            sectionHeader(title: "近 6 个月收支", subtitle: "收入与支出逐月对比")

            Chart {
                ForEach(totals) { point in
                    let label = FinFlowFormat.monthTitle(point.monthStart, calendar: calendar)

                    BarMark(
                        x: .value("月份", label),
                        y: .value("金额", doubleValue(point.income))
                    )
                    .foregroundStyle(FinFlowColor.income)
                    .position(by: .value("类型", "收入"))
                    .cornerRadius(2)

                    BarMark(
                        x: .value("月份", label),
                        y: .value("金额", doubleValue(point.expense))
                    )
                    .foregroundStyle(FinFlowColor.expense)
                    .position(by: .value("类型", "支出"))
                    .cornerRadius(2)
                }
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let label = value.as(String.self) {
                            Text(label)
                                .font(FinFlowFont.micro)
                                .foregroundStyle(FinFlowColor.textTertiary)
                        }
                    }
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 154)
            .accessibilityLabel("近 6 个月收入与支出对比图")

            HStack(spacing: FinFlowLayout.moduleSpacing) {
                legendDot(color: FinFlowColor.income, label: "收入")
                legendDot(color: FinFlowColor.expense, label: "支出")
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: FinFlowLayout.microSpacing) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
        }
    }

    // MARK: Annual totals

    private var annualSection: some View {
        let totals = trailingYearTotals
        let income = totals.reduce(Decimal.zero) { $0 + $1.income }
        let expense = totals.reduce(Decimal.zero) { $0 + $1.expense }
        let net = income - expense

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            sectionHeader(title: "年度统计", subtitle: "近 12 个月累计")

            HStack(alignment: .top, spacing: 0) {
                summaryMetric(label: "收入", amount: income, tint: FinFlowColor.income)
                summaryDivider
                summaryMetric(label: "支出", amount: expense, tint: FinFlowColor.expense)
                summaryDivider
                summaryMetric(label: "净结余", amount: net, tint: net >= 0 ? FinFlowColor.ink : FinFlowColor.expense)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("statistics.annualSummary")
    }

    private var trailingYearTotals: [MonthTotals] {
        FinanceCalculator.monthlyTotals(
            transactions: transactions,
            months: 12,
            endingAt: anchorMonth,
            calendar: calendar
        )
    }

    // MARK: Insights drawer

    private var insightDrawer: some View {
        let rows = insightRows

        return VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            sectionHeader(title: "本月洞察", subtitle: nil)
            FFElasticDrawer(
                isExpanded: $drawerExpanded,
                collapsedHeight: 156,
                expandedHeight: 392
            ) {
                VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                    Capsule(style: .continuous)
                        .fill(FinFlowColor.hairline)
                        .frame(width: 34, height: 4)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 2)

                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(FinFlowFormat.monthTitle(anchorMonth, calendar: calendar))财务洞察")
                                .font(FinFlowFont.label)
                                .foregroundStyle(FinFlowColor.ink)
                            Text(drawerExpanded ? "点按或向下拖动收起" : "点按或向上拖动展开全部")
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textSecondary)
                        }
                        Spacer(minLength: FinFlowLayout.tightSpacing)
                        Image(systemName: drawerExpanded ? "chevron.down" : "chevron.up")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(FinFlowColor.textTertiary)
                            .frame(width: 30, height: 30)
                    }

                    ForEach(rows) { row in
                        insightRow(row)
                    }

                    Spacer(minLength: 0)
                }
                .padding(FinFlowLayout.pageHorizontal)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .background(
                FinFlowColor.surface,
                in: RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
            )
            .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous))
            .onTapGesture {
                FinFlowHaptics.light()
                withAnimation(reduceMotion ? nil : FinFlowMotion.drawer) {
                    drawerExpanded.toggle()
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("statistics.insights")
        }
    }

    private func insightRow(_ row: InsightRow) -> some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Image(systemName: row.symbol)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(row.tint)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Text(row.detail)
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)

            Text(row.value)
                .font(FinFlowFont.strong)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Shared header/footer

    private func sectionHeader(title: String, subtitle: String?) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(title)
                .font(FinFlowFont.title)
                .foregroundStyle(FinFlowColor.ink)
            if let subtitle {
                Text(subtitle)
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }
        }
    }

    private var privacyFootnote: some View {
        HStack(spacing: FinFlowLayout.tightSpacing) {
            Image(systemName: "lock.fill")
                .font(.system(size: 9, weight: .semibold))
            Text("统计由本机真实账单实时计算 · 不读取银行或支付平台数据")
                .font(FinFlowFont.caption)
        }
        .foregroundStyle(FinFlowColor.textTertiary)
        .frame(maxWidth: .infinity)
        .padding(.top, FinFlowSpacing.xs)
        .accessibilityElement(children: .combine)
    }

    // MARK: Derived data

    private var monthBounds: (start: Date, end: Date) {
        FinanceCalculator.monthBounds(containing: anchorMonth, calendar: calendar)
    }

    private var monthSummary: PeriodSummary {
        FinanceCalculator.summary(
            transactions: transactions,
            start: monthBounds.start,
            end: monthBounds.end
        )
    }

    private var previousMonthSummary: PeriodSummary {
        let bounds = FinanceCalculator.previousMonthBounds(relativeTo: anchorMonth, calendar: calendar)
        return FinanceCalculator.summary(
            transactions: transactions,
            start: bounds.start,
            end: bounds.end
        )
    }

    private var rawBreakdown: [CategorySpending] {
        FinanceCalculator.categoryBreakdown(
            transactions: transactions,
            start: monthBounds.start,
            end: monthBounds.end,
            kind: .expense
        )
    }

    private var displaySlices: [ChartSlice] {
        let raw = rawBreakdown
        guard raw.count > 1 else {
            return raw.map {
                ChartSlice(
                    id: $0.id,
                    name: $0.name,
                    icon: $0.icon,
                    colorHex: $0.colorHex,
                    amount: $0.amount,
                    share: $0.share
                )
            }
        }

        // Slices under 4% become hard to tell apart in a donut and its legend.
        // Keep at most six named categories and roll the small tail into 其他.
        let total = raw.reduce(Decimal.zero) { $0 + $1.amount }
        var major: [CategorySpending] = []
        var minor: [CategorySpending] = []
        for (index, item) in raw.enumerated() {
            if index < 6 && item.share >= 0.04 {
                major.append(item)
            } else {
                minor.append(item)
            }
        }

        var slices = major.map {
            ChartSlice(
                id: $0.id,
                name: $0.name,
                icon: $0.icon,
                colorHex: $0.colorHex,
                amount: $0.amount,
                share: $0.share
            )
        }

        let minorAmount = minor.reduce(Decimal.zero) { $0 + $1.amount }
        if minorAmount > 0 {
            let minorShare = total > 0
                ? NSDecimalNumber(decimal: minorAmount / total).doubleValue
                : 0
            slices.append(
                ChartSlice(
                    id: "other",
                    name: "其他",
                    icon: "ellipsis.circle.fill",
                    colorHex: "#8E8172",
                    amount: minorAmount,
                    share: minorShare
                )
            )
        }
        return slices
    }

    private var monthTrend: TrendData {
        let trendNow: Date
        if calendar.isDate(anchorMonth, equalTo: now, toGranularity: .month) {
            trendNow = now
        } else {
            trendNow = calendar.date(byAdding: .day, value: -1, to: monthBounds.end) ?? anchorMonth
        }
        return FinanceCalculator.spendingTrend(
            transactions: transactions,
            range: .month,
            now: trendNow,
            calendar: calendar
        )
    }

    private var monthlyTotals: [MonthTotals] {
        FinanceCalculator.monthlyTotals(
            transactions: transactions,
            months: 6,
            endingAt: anchorMonth,
            calendar: calendar
        )
    }

    private var insightRows: [InsightRow] {
        let summary = monthSummary
        let bounds = monthBounds
        var rows: [InsightRow] = []

        if let top = rawBreakdown.first {
            rows.append(
                InsightRow(
                    id: "category",
                    symbol: top.icon,
                    title: "最大支出类别",
                    value: top.name,
                    detail: "\(FinFlowFormat.money(top.amount)) · 占本月支出 \(FinFlowFormat.percent(top.share, fractionDigits: 0))",
                    tint: FinFlowColor.chartColor(at: 0)
                )
            )
        } else {
            rows.append(
                InsightRow(
                    id: "category",
                    symbol: "chart.pie",
                    title: "最大支出类别",
                    value: "暂无",
                    detail: "这个月还没有支出记录",
                    tint: FinFlowColor.textTertiary
                )
            )
        }

        if let largest = transactions
            .filter({ $0.kind == .expense && $0.date >= bounds.start && $0.date < bounds.end })
            .max(by: { $0.amount < $1.amount }) {
            rows.append(
                InsightRow(
                    id: "largest",
                    symbol: "arrow.up.right",
                    title: "最大单笔支出",
                    value: FinFlowFormat.money(largest.amount),
                    detail: "\(largest.displayTitle) · \(FinFlowFormat.relativeDay(largest.date, now: now))",
                    tint: FinFlowColor.expense
                )
            )
        }

        let dayCount: Int
        if calendar.isDate(anchorMonth, equalTo: now, toGranularity: .month) {
            dayCount = max(calendar.component(.day, from: now), 1)
        } else {
            dayCount = max(calendar.range(of: .day, in: .month, for: bounds.start)?.count ?? 30, 1)
        }
        let average = summary.expense / Decimal(dayCount)
        rows.append(
            InsightRow(
                id: "average",
                symbol: "calendar",
                title: "日均支出",
                value: FinFlowFormat.money(average),
                detail: "按 \(dayCount) 天计算",
                tint: FinFlowColor.brandInk
            )
        )

        let previous = previousMonthSummary
        let delta = summary.expense - previous.expense
        let deltaText: String
        if previous.expense > 0 {
            deltaText = "\(delta >= 0 ? "+" : "−")\(FinFlowFormat.money(abs(delta)))"
        } else {
            deltaText = "—"
        }
        rows.append(
            InsightRow(
                id: "comparison",
                symbol: "arrow.left.arrow.right",
                title: "较上月支出",
                value: deltaText,
                detail: "上月支出 \(FinFlowFormat.money(previous.expense))",
                tint: delta > 0 ? FinFlowColor.expense : FinFlowColor.income
            )
        )

        let active = FinanceCalculator.activeBudgets(
            budgets,
            forMonthContaining: anchorMonth,
            calendar: calendar
        )
        if let overall = active.first(where: { $0.category == nil }) {
            let snapshot = FinanceCalculator.budgetSnapshot(limit: overall.amount, spent: summary.expense)
            rows.append(
                InsightRow(
                    id: "budget",
                    symbol: snapshot.status.symbolName,
                    title: "总预算",
                    value: snapshot.status.title,
                    detail: snapshot.remaining >= 0
                        ? "剩余 \(FinFlowFormat.money(snapshot.remaining))"
                        : "超支 \(FinFlowFormat.money(-snapshot.remaining))",
                    tint: snapshot.status == .onTrack
                        ? FinFlowColor.brand
                        : (snapshot.status == .nearLimit ? FinFlowColor.warning : FinFlowColor.expense)
                )
            )
        } else {
            rows.append(
                InsightRow(
                    id: "budget",
                    symbol: "gauge.with.dots.needle.33percent",
                    title: "总预算",
                    value: "未设置",
                    detail: "在预算管理中设置总预算",
                    tint: FinFlowColor.textTertiary
                )
            )
        }

        return rows
    }

    private func doubleValue(_ amount: Decimal) -> Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }

    // MARK: Actions

    private func shiftMonth(_ delta: Int) {
        guard let shifted = calendar.date(byAdding: .month, value: delta, to: monthBounds.start) else { return }
        FinFlowHaptics.selection()
        withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
            anchorMonth = shifted
        }
    }
}
