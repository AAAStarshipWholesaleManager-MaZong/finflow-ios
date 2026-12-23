import SwiftData
import SwiftUI

/// Monthly report sheet summarising the selected month's real ledger data:
/// totals, savings rate, category breakdown, largest expenses and budget status.
struct MonthlyReportSheet: View {
    let monthAnchor: Date

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]

    @State private var now = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var calendar: Calendar { .current }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                FinFlowSheetHeader(
                    title: "月度报告",
                    subtitle: "\(FinFlowFormat.monthYearTitle(monthAnchor, calendar: calendar)) · 基于本机真实账单",
                    closeAccessibilityLabel: "关闭月度报告",
                    onClose: { dismiss() }
                )

                hero
                categorySection
                topExpensesSection
                budgetSection
                privacyFootnote
            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .padding(.top, FinFlowSpacing.xs)
            .padding(.bottom, FinFlowSpacing.xl)
        }
        .background(FinFlowColor.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .presentationBackground(FinFlowColor.background)
        .onAppear {
            now = .now
        }
    }

    // MARK: Hero

    private var hero: some View {
        let summary = monthSummary
        let previous = previousSummary
        let delta = summary.expense - previous.expense

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(FinFlowFormat.monthTitle(monthAnchor, calendar: calendar))支出")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Spacer()
                Text("月度报告")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
            }

            MoneyText(
                amount: summary.expense,
                sign: .none,
                font: FinFlowFont.amountLarge,
                color: FinFlowColor.ink
            )

            Text(
                previous.expense > 0
                    ? "较上月支出 \(delta >= 0 ? "+" : "−")\(FinFlowFormat.money(abs(delta)))"
                    : "上月没有支出记录"
            )
            .font(FinFlowFont.caption)
            .monospacedDigit()
            .foregroundStyle(previous.expense > 0 && delta > 0 ? FinFlowColor.expense : FinFlowColor.textSecondary)

            FinFlowDivider()

            HStack(alignment: .top, spacing: 0) {
                heroMetric(label: "收入", amount: summary.income, tint: FinFlowColor.income)
                heroDivider
                heroMetric(label: "净结余", amount: summary.net, tint: summary.net >= 0 ? FinFlowColor.ink : FinFlowColor.expense)
                heroDivider
                VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                    Text("储蓄率")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Text(summary.income > 0 ? FinFlowFormat.percent(summary.savingsRate) : "—")
                        .font(FinFlowFont.label)
                        .monospacedDigit()
                        .foregroundStyle(FinFlowColor.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Text("本月共记录 \(summary.transactionCount) 笔收支")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textTertiary)
        }
        .padding(FinFlowLayout.pageHorizontal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
        )
        .overlay {
            FFGlowBorder(cornerRadius: FinFlowRadius.container, isActive: !reduceMotion)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("report.hero")
    }

    private func heroMetric(label: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(label)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            MoneyText(amount: amount, sign: .none, font: FinFlowFont.label, color: tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(width: 1, height: 30)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }

    // MARK: Categories

    private var categorySection: some View {
        let breakdown = rawBreakdown

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            Text("支出分类")
                .font(FinFlowFont.title)
                .foregroundStyle(FinFlowColor.ink)

            if breakdown.isEmpty {
                Text("这个月还没有支出记录。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .padding(FinFlowLayout.groupSpacing)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ffInputCard()
            } else {
                VStack(spacing: FinFlowLayout.groupSpacing) {
                    ForEach(breakdown.prefix(8)) { item in
                        categoryBar(item)
                    }
                }
                .padding(FinFlowLayout.groupSpacing)
                .ffInputCard()
            }
        }
    }

    private func categoryBar(_ item: CategorySpending) -> some View {
        let tint = Color(hexString: item.colorHex)

        return VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            HStack(spacing: FinFlowLayout.tightSpacing) {
                Image(systemName: item.icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(tint.opacity(0.12)))

                Text(item.name)
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                    .lineLimit(1)

                Text(FinFlowFormat.percent(item.share, fractionDigits: 0))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)

                Spacer(minLength: FinFlowLayout.tightSpacing)

                MoneyText(amount: item.amount, sign: .none, font: FinFlowFont.label, color: FinFlowColor.ink)
            }

            GeometryReader { proxy in
                let width = max(proxy.size.width, 1)
                ZStack(alignment: .leading) {
                    Capsule().fill(FinFlowColor.surfaceMuted)
                    Capsule()
                        .fill(tint)
                        .frame(width: max(6, width * min(max(item.share, 0), 1)))
                }
            }
            .frame(height: 7)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Largest expenses

    private var topExpensesSection: some View {
        let largest = transactions
            .filter { $0.kind == .expense && $0.date >= monthBounds.start && $0.date < monthBounds.end }
            .sorted { $0.amount > $1.amount }
            .prefix(3)

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            Text("最大支出")
                .font(FinFlowFont.title)
                .foregroundStyle(FinFlowColor.ink)

            if largest.isEmpty {
                Text("这个月还没有支出记录。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .padding(FinFlowLayout.groupSpacing)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ffInputCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(largest), id: \.id) { transaction in
                        LedgerRow(entry: .transaction(transaction), now: now)
                            .padding(.vertical, FinFlowLayout.groupSpacing)

                        if transaction.id != largest.last?.id {
                            FinFlowDivider()
                        }
                    }
                }
                .padding(.horizontal, FinFlowLayout.groupSpacing)
                .ffInputCard()
            }
        }
    }

    // MARK: Budgets

    private var budgetSection: some View {
        let bounds = monthBounds
        let active = FinanceCalculator.activeBudgets(
            budgets,
            forMonthContaining: monthAnchor,
            calendar: calendar
        )
        let overall = active.first { $0.category == nil }
        let totalExpense = FinanceCalculator.expenseTotal(
            transactions: transactions,
            start: bounds.start,
            end: bounds.end
        )
        let categoryBudgets = active.filter { $0.category != nil }

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            Text("预算回顾")
                .font(FinFlowFont.title)
                .foregroundStyle(FinFlowColor.ink)

            if let overall {
                let snapshot = FinanceCalculator.budgetSnapshot(limit: overall.amount, spent: totalExpense)
                VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                    HStack {
                        Text("总预算")
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.ink)
                        Spacer()
                        budgetStatusChip(snapshot.status)
                    }
                    Text("已用 \(FinFlowFormat.money(snapshot.spent)) / \(FinFlowFormat.money(snapshot.limit))")
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(FinFlowColor.textSecondary)
                    GeometryReader { proxy in
                        let width = max(proxy.size.width, 1)
                        ZStack(alignment: .leading) {
                            Capsule().fill(FinFlowColor.surfaceMuted)
                            Capsule()
                                .fill(budgetTint(snapshot.status))
                                .frame(width: max(8, width * min(max(snapshot.progress, 0), 1)))
                        }
                    }
                    .frame(height: 9)
                    Text(snapshot.remaining >= 0
                        ? "剩余 \(FinFlowFormat.money(snapshot.remaining))"
                        : "超支 \(FinFlowFormat.money(-snapshot.remaining))")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(snapshot.remaining >= 0 ? FinFlowColor.textSecondary : FinFlowColor.expense)
                }
                .padding(FinFlowLayout.groupSpacing)
                .ffInputCard()
            } else {
                Text("这个月没有生效的总预算。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .padding(FinFlowLayout.groupSpacing)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ffInputCard()
            }

            if !categoryBudgets.isEmpty {
                VStack(spacing: 0) {
                    ForEach(categoryBudgets) { budget in
                        let category = budget.category
                        let spent = FinanceCalculator.categoryExpense(
                            transactions: transactions,
                            categoryID: category?.id,
                            start: bounds.start,
                            end: bounds.end
                        )
                        let snapshot = FinanceCalculator.budgetSnapshot(limit: budget.amount, spent: spent)
                        HStack(spacing: FinFlowLayout.tightSpacing) {
                            Image(systemName: category?.icon ?? "questionmark.circle.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(category.map { Color(hexString: $0.colorHex) } ?? FinFlowColor.textTertiary)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(FinFlowColor.surfaceMuted))

                            Text(category?.name ?? "已删除的分类")
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.ink)

                            Spacer(minLength: FinFlowLayout.tightSpacing)

                            Text("\(FinFlowFormat.money(spent)) / \(FinFlowFormat.money(budget.amount))")
                                .font(FinFlowFont.caption)
                                .monospacedDigit()
                                .foregroundStyle(FinFlowColor.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

                            budgetStatusChip(snapshot.status)
                        }
                        .padding(.vertical, FinFlowLayout.groupSpacing)

                        if budget.id != categoryBudgets.last?.id {
                            FinFlowDivider()
                        }
                    }
                }
                .padding(.horizontal, FinFlowLayout.groupSpacing)
                .ffInputCard()
            }
        }
    }

    private func budgetStatusChip(_ status: BudgetStatus) -> some View {
        Text(status.title)
            .font(FinFlowFont.caption)
            .fontWeight(.semibold)
            .foregroundStyle(budgetTint(status))
            .padding(.horizontal, FinFlowLayout.tightSpacing)
            .padding(.vertical, 4)
            .background(Capsule().fill(budgetTint(status).opacity(0.11)))
    }

    private func budgetTint(_ status: BudgetStatus) -> Color {
        switch status {
        case .onTrack: FinFlowColor.brand
        case .nearLimit: FinFlowColor.warning
        case .exceeded: FinFlowColor.expense
        }
    }

    private var privacyFootnote: some View {
        HStack(spacing: FinFlowLayout.tightSpacing) {
            Image(systemName: "lock.fill")
                .font(.system(size: 9, weight: .semibold))
            Text("报告完全由本机账单生成，不会上传任何数据。")
                .font(FinFlowFont.caption)
        }
        .foregroundStyle(FinFlowColor.textTertiary)
        .frame(maxWidth: .infinity)
        .padding(.top, FinFlowSpacing.xs)
        .accessibilityElement(children: .combine)
    }

    // MARK: Derived data

    private var monthBounds: (start: Date, end: Date) {
        FinanceCalculator.monthBounds(containing: monthAnchor, calendar: calendar)
    }

    private var monthSummary: PeriodSummary {
        FinanceCalculator.summary(
            transactions: transactions,
            start: monthBounds.start,
            end: monthBounds.end
        )
    }

    private var previousSummary: PeriodSummary {
        let bounds = FinanceCalculator.previousMonthBounds(relativeTo: monthAnchor, calendar: calendar)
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
}
