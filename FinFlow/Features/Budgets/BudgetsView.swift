import Charts
import SwiftData
import SwiftUI

private enum BudgetEditorTarget: Identifiable {
    case new
    case edit(Budget)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let budget): "edit-\(budget.id.uuidString)"
        }
    }
}

struct BudgetsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    @State private var anchorMonth = Date()
    @State private var editorTarget: BudgetEditorTarget?
    @State private var pendingDelete: Budget?
    @State private var errorMessage: String?
    @State private var now = Date()

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                        monthNavigator
                            .ffStaggeredAppear(0)

                        overallSection
                            .ffStaggeredAppear(1)

                        categorySection
                            .ffStaggeredAppear(2)

                        historySection
                            .ffStaggeredAppear(3)

                        privacyFootnote
                    }
                    .padding(.horizontal, FinFlowLayout.pageHorizontal)
                    .padding(.top, FinFlowLayout.tightSpacing)
                    .padding(.bottom, FinFlowSpacing.xl)
                }
                .scrollIndicators(.hidden)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    addButton
                        .padding(.horizontal, FinFlowLayout.pageHorizontal)
                        .padding(.top, FinFlowLayout.tightSpacing)
                        .padding(.bottom, FinFlowLayout.navigationBottomGap)
                        .background(FinFlowColor.background)
                }
            }
            .navigationTitle("预算管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(item: $editorTarget) { target in
                BudgetEditorSheet(target: target, monthAnchor: anchorMonth)
            }
            .confirmationDialog(
                "删除这个预算？",
                isPresented: Binding(
                    get: { pendingDelete != nil },
                    set: { if !$0 { pendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let budget = pendingDelete {
                    Button("删除预算", role: .destructive) {
                        deleteBudget(budget)
                    }
                }
                Button("取消", role: .cancel) { pendingDelete = nil }
            } message: {
                Text("删除后不再追踪该预算，历史账单不会受影响。")
            }
            .alert("操作失败", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .onAppear {
            now = .now
        }
    }

    // MARK: Month navigator

    private var monthNavigator: some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(FinFlowColor.surface))
                    .overlay(Circle().strokeBorder(FinFlowColor.hairline.opacity(0.85), lineWidth: 0.8))
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.90))
            .accessibilityLabel("上个月")

            Text(FinFlowFormat.monthYearTitle(anchorMonth, calendar: calendar))
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
                .frame(minWidth: 104)
                .accessibilityIdentifier("budgets.monthTitle")

            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(FinFlowColor.surface))
                    .overlay(Circle().strokeBorder(FinFlowColor.hairline.opacity(0.85), lineWidth: 0.8))
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.90))
            .accessibilityLabel("下个月")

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
                        .padding(.horizontal, FinFlowLayout.groupSpacing)
                        .frame(height: 32)
                        .background(Capsule().fill(FinFlowColor.brand.opacity(0.10)))
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.94))
            }
        }
    }

    // MARK: Overall budget

    private var overallSection: some View {
        let bounds = monthBounds
        let active = activeBudgets
        let overall = active.first { $0.category == nil }
        let totalExpense = FinanceCalculator.expenseTotal(
            transactions: transactions,
            start: bounds.start,
            end: bounds.end
        )

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text("总预算")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                Spacer()
                if let overall {
                    Button {
                        FinFlowHaptics.selection()
                        editorTarget = .edit(overall)
                    } label: {
                        Text("编辑")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.brandInk)
                            .frame(minHeight: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.95))
                    .accessibilityIdentifier("budgets.editOverall")
                }
            }

            if let overall {
                let snapshot = FinanceCalculator.budgetSnapshot(limit: overall.amount, spent: totalExpense)
                let tint = tint(for: snapshot.status)

                FFTiltPanel(cornerRadius: FinFlowRadius.container) {
                    VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                        HStack(alignment: .top, spacing: FinFlowLayout.groupSpacing) {
                            VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                                Text("已用")
                                    .font(FinFlowFont.caption)
                                    .foregroundStyle(FinFlowColor.textSecondary)
                                MoneyText(
                                    amount: snapshot.spent,
                                    sign: .none,
                                    font: .system(size: 30, weight: .bold, design: .rounded),
                                    color: FinFlowColor.ink
                                )
                                    .accessibilityIdentifier("budgets.overallSpent")
                            }

                            Spacer(minLength: FinFlowLayout.tightSpacing)

                            statusChip(snapshot.status, tint: tint)
                        }

                        budgetProgressBar(progress: snapshot.progress, tint: tint)

                        HStack(alignment: .firstTextBaseline) {
                            Text("预算 \(FinFlowFormat.money(snapshot.limit))")
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textSecondary)
                            Spacer()
                            Text(snapshot.remaining >= 0
                                ? "剩余 \(FinFlowFormat.money(snapshot.remaining))"
                                : "超支 \(FinFlowFormat.money(-snapshot.remaining))")
                                .font(FinFlowFont.caption)
                                .foregroundStyle(snapshot.remaining >= 0 ? FinFlowColor.textSecondary : FinFlowColor.expense)
                        }

                        Text("已使用 \(FinFlowFormat.percent(max(snapshot.ratio, 0), fractionDigits: 0))")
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
                        if snapshot.status != .onTrack {
                            FFGlowBorder(cornerRadius: FinFlowRadius.container, isActive: true)
                        }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("budgets.overallCard")
            } else {
                VStack(spacing: FinFlowLayout.groupSpacing) {
                    Image(systemName: "gauge.with.dots.needle.33percent")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(FinFlowColor.textTertiary)
                    Text("还没有总预算")
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    Text("设定一个每月总支出上限，进度接近或超过上限时会提醒你。")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        FinFlowHaptics.selection()
                        editorTarget = .new
                    } label: {
                        Text("设置总预算")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.brandInk)
                            .padding(.horizontal, FinFlowLayout.groupSpacing)
                            .frame(height: 36)
                            .background(Capsule().fill(FinFlowColor.brand.opacity(0.11)))
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.95))
                    .accessibilityIdentifier("budgets.setOverall")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, FinFlowSpacing.lg)
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .background(
                    FinFlowColor.surface,
                    in: RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
                        .strokeBorder(FinFlowColor.hairline.opacity(0.8), lineWidth: 0.8)
                )
            }
        }
    }

    // MARK: Category budgets

    private var categorySection: some View {
        let bounds = monthBounds
        let categoryBudgets = activeBudgets.filter { $0.category != nil }

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text("分类预算")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                Spacer()
                Button {
                    FinFlowHaptics.selection()
                    editorTarget = .new
                } label: {
                    Label("添加", systemImage: "plus")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.brandInk)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.95))
                .accessibilityIdentifier("budgets.addCategory")
            }

            if categoryBudgets.isEmpty {
                Text("还没有分类预算。可以为餐饮、购物等单独设定上限，避免某一类悄悄超支。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(FinFlowLayout.groupSpacing)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ffInputCard()
            } else {
                VStack(spacing: FinFlowLayout.groupSpacing) {
                    ForEach(categoryBudgets) { budget in
                        categoryBudgetRow(budget, bounds: bounds)
                    }
                }
            }
        }
    }

    private func categoryBudgetRow(
        _ budget: Budget,
        bounds: (start: Date, end: Date)
    ) -> some View {
        let category = budget.category
        let spent = FinanceCalculator.categoryExpense(
            transactions: transactions,
            categoryID: category?.id,
            start: bounds.start,
            end: bounds.end
        )
        let snapshot = FinanceCalculator.budgetSnapshot(limit: budget.amount, spent: spent)
        let tint = tint(for: snapshot.status)
        let categoryTint = category.map { Color(hexString: $0.colorHex) } ?? FinFlowColor.textTertiary

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(spacing: FinFlowLayout.groupSpacing) {
                ZStack {
                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        .fill(categoryTint.opacity(0.12))
                    Image(systemName: category?.icon ?? "questionmark.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(categoryTint)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                    Text(category?.name ?? "已删除的分类")
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    Text("已用 \(FinFlowFormat.money(snapshot.spent)) / \(FinFlowFormat.money(snapshot.limit))")
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                statusChip(snapshot.status, tint: tint)

                Menu {
                    Button {
                        FinFlowHaptics.selection()
                        editorTarget = .edit(budget)
                    } label: {
                        Label("编辑预算", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        pendingDelete = budget
                    } label: {
                        Label("删除预算", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(FinFlowColor.textTertiary)
                        .frame(width: 30, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("预算更多操作")
            }

            budgetProgressBar(progress: snapshot.progress, tint: tint)

            HStack(alignment: .firstTextBaseline) {
                Text("已使用 \(FinFlowFormat.percent(max(snapshot.ratio, 0), fractionDigits: 0))")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
                Spacer()
                Text(snapshot.remaining >= 0
                    ? "剩余 \(FinFlowFormat.money(snapshot.remaining))"
                    : "超支 \(FinFlowFormat.money(-snapshot.remaining))")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(snapshot.remaining >= 0 ? FinFlowColor.textSecondary : FinFlowColor.expense)
            }
        }
        .padding(FinFlowLayout.groupSpacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay {
            if snapshot.status != .onTrack {
                FFGlowBorder(cornerRadius: FinFlowRadius.control, isActive: true)
            }
        }
        .ffInputCard()
        .accessibilityElement(children: .contain)
    }

    // MARK: History

    private var historySection: some View {
        let history = FinanceCalculator.monthlyBudgetHistory(
            budgets: budgets,
            transactions: transactions,
            months: 6,
            endingAt: anchorMonth,
            calendar: calendar
        )

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                Text("近 6 个月")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                Text("柱形为实际支出，虚线为当月生效的总预算。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            if history.contains(where: { $0.budget != nil }) {
                Chart(history) { point in
                    BarMark(
                        x: .value("月份", FinFlowFormat.monthTitle(point.monthStart, calendar: calendar)),
                        y: .value("支出", NSDecimalNumber(decimal: point.spent).doubleValue)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [FinFlowColor.brand, FinFlowColor.brand.opacity(0.5)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .cornerRadius(4)

                    if let budget = point.budget {
                        LineMark(
                            x: .value("月份", FinFlowFormat.monthTitle(point.monthStart, calendar: calendar)),
                            y: .value("预算", NSDecimalNumber(decimal: budget).doubleValue)
                        )
                        .foregroundStyle(FinFlowColor.warning)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        .interpolationMethod(.catmullRom)
                    }
                }
                .chartXAxis {
                    AxisMarks { value in
                        AxisValueLabel {
                            if let label = value.as(String.self) {
                                Text(label)
                                    .font(FinFlowFont.caption)
                                    .foregroundStyle(FinFlowColor.textTertiary)
                            }
                        }
                    }
                }
                .chartYAxis(.hidden)
                .frame(height: 150)
                .padding(.horizontal, FinFlowLayout.groupSpacing)
                .padding(.vertical, FinFlowLayout.groupSpacing)
                .background(
                    FinFlowColor.surface,
                    in: RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
                        .strokeBorder(FinFlowColor.hairline.opacity(0.8), lineWidth: 0.8)
                )
                .accessibilityLabel("近 6 个月预算与支出对比图")
            } else {
                Text("还没有生效的总预算。设置后这里会显示每月支出与预算的对比。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(FinFlowLayout.groupSpacing)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ffInputCard()
            }

            VStack(spacing: 0) {
                ForEach(history) { point in
                    historyRow(point)

                    if point.id != history.last?.id {
                        FinFlowDivider()
                    }
                }
            }
        }
    }

    private func historyRow(_ point: BudgetHistoryPoint) -> some View {
        let label = FinFlowFormat.monthYearTitle(point.monthStart, calendar: calendar)
        let stateText: String
        let stateTint: Color

        if let budget = point.budget {
            let snapshot = FinanceCalculator.budgetSnapshot(limit: budget, spent: point.spent)
            switch snapshot.status {
            case .onTrack:
                stateText = "正常"
                stateTint = FinFlowColor.brandInk
            case .nearLimit:
                stateText = "接近上限"
                stateTint = FinFlowColor.warning
            case .exceeded:
                stateText = "已超支"
                stateTint = FinFlowColor.expense
            }
        } else {
            stateText = "未设置"
            stateTint = FinFlowColor.textTertiary
        }

        return HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.groupSpacing) {
            Text(label)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .frame(width: 76, alignment: .leading)

            MoneyText(amount: point.spent, sign: .none, font: FinFlowFont.label, color: FinFlowColor.ink)

            if let budget = point.budget {
                Text("/ \(FinFlowFormat.money(budget))")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)

            Text(stateText)
                .font(FinFlowFont.caption)
                .foregroundStyle(stateTint)
        }
        .padding(.vertical, FinFlowLayout.groupSpacing)
    }

    // MARK: Shared pieces

    private func budgetProgressBar(progress: Double, tint: Color) -> some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)
            let clamped = min(max(progress, 0), 1)
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(FinFlowColor.surfaceMuted)
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tint, tint.opacity(0.68)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(8, width * clamped))
            }
        }
        .frame(height: 10)
        .animation(reduceMotion ? nil : FinFlowMotion.value, value: progress)
        .accessibilityHidden(true)
    }

    private func statusChip(_ status: BudgetStatus, tint: Color) -> some View {
        HStack(spacing: FinFlowLayout.microSpacing) {
            Image(systemName: status.symbolName)
                .font(.system(size: 9, weight: .bold))
            Text(status.title)
                .font(FinFlowFont.caption)
                .fontWeight(.semibold)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, FinFlowLayout.tightSpacing)
        .padding(.vertical, 5)
        .background(Capsule(style: .continuous).fill(tint.opacity(0.11)))
        .accessibilityLabel("预算状态：\(status.title)")
    }

    private func tint(for status: BudgetStatus) -> Color {
        switch status {
        case .onTrack: FinFlowColor.brand
        case .nearLimit: FinFlowColor.warning
        case .exceeded: FinFlowColor.expense
        }
    }

    private var addButton: some View {
        Button {
            FinFlowHaptics.selection()
            editorTarget = .new
        } label: {
            Label("设置预算", systemImage: "plus")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        .fill(FinFlowColor.brand)
                )
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
        .accessibilityIdentifier("budgets.add")
    }

    private var privacyFootnote: some View {
        HStack(spacing: FinFlowLayout.tightSpacing) {
            Image(systemName: "lock.fill")
                .font(.system(size: 9, weight: .semibold))
            Text("预算只根据本机账单计算，不连接银行账户。")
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

    private var activeBudgets: [Budget] {
        FinanceCalculator.activeBudgets(budgets, forMonthContaining: anchorMonth, calendar: calendar)
    }

    // MARK: Actions

    private func shiftMonth(_ delta: Int) {
        guard let shifted = calendar.date(byAdding: .month, value: delta, to: monthBounds.start) else { return }
        FinFlowHaptics.selection()
        withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
            anchorMonth = shifted
        }
    }

    private func deleteBudget(_ budget: Budget) {
        modelContext.delete(budget)
        do {
            try modelContext.save()
            FinFlowHaptics.success()
            pendingDelete = nil
        } catch {
            modelContext.rollback()
            errorMessage = "删除预算失败，请稍后重试。"
        }
    }
}

// MARK: - Budget editor

private struct BudgetEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \Budget.createdAt) private var budgets: [Budget]
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    let target: BudgetEditorTarget
    let monthAnchor: Date

    @State private var selectedCategoryID: UUID?
    @State private var amountText: String
    @State private var errorMessage: String?

    private var calendar: Calendar { .current }

    init(target: BudgetEditorTarget, monthAnchor: Date) {
        self.target = target
        self.monthAnchor = monthAnchor
        switch target {
        case .new:
            _selectedCategoryID = State(initialValue: nil)
            _amountText = State(initialValue: "")
        case .edit(let budget):
            _selectedCategoryID = State(initialValue: budget.category?.id)
            _amountText = State(initialValue: Self.editableAmountText(budget.amount))
        }
    }

    private var isEditing: Bool {
        if case .edit = target { return true }
        return false
    }

    private var targetMonthStart: Date {
        FinanceCalculator.monthBounds(containing: monthAnchor, calendar: calendar).start
    }

    private var expenseCategories: [Category] {
        categories.filter { $0.kind == .expense }
    }

    private var selectedCategory: Category? {
        guard let selectedCategoryID else { return nil }
        return categories.first { $0.id == selectedCategoryID }
    }

    private var amountDecimal: Decimal? {
        guard let value = FinFlowFormat.parseAmount(amountText), value > 0 else { return nil }
        return value
    }

    private var scopeTitle: String {
        selectedCategory?.name ?? "总预算"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                    VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                        Text("预算范围")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                            .padding(.leading, 2)

                        if isEditing {
                            HStack(spacing: FinFlowLayout.groupSpacing) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                        .fill(FinFlowColor.brand.opacity(0.10))
                                    Image(systemName: selectedCategory?.icon ?? "gauge.with.dots.needle.33percent")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(FinFlowColor.brandInk)
                                }
                                .frame(width: 40, height: 40)

                                VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                                    Text(scopeTitle)
                                        .font(FinFlowFont.label)
                                        .foregroundStyle(FinFlowColor.ink)
                                    Text(isEditing ? "范围在创建后不可更改。" : "预算从 \(FinFlowFormat.monthYearTitle(targetMonthStart, calendar: calendar)) 起生效。")
                                        .font(FinFlowFont.caption)
                                        .foregroundStyle(FinFlowColor.textSecondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(FinFlowLayout.groupSpacing)
                            .ffInputCard()
                        } else {
                            Menu {
                                Button {
                                    selectedCategoryID = nil
                                    FinFlowHaptics.selection()
                                } label: {
                                    Label("总预算", systemImage: selectedCategoryID == nil ? "checkmark" : "gauge.with.dots.needle.33percent")
                                }
                                ForEach(expenseCategories) { category in
                                    Button {
                                        selectedCategoryID = category.id
                                        FinFlowHaptics.selection()
                                    } label: {
                                        Label(category.name, systemImage: category.icon)
                                    }
                                }
                            } label: {
                                HStack(spacing: FinFlowLayout.groupSpacing) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                            .fill(FinFlowColor.brand.opacity(0.10))
                                        Image(systemName: selectedCategory?.icon ?? "gauge.with.dots.needle.33percent")
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(FinFlowColor.brandInk)
                                    }
                                    .frame(width: 40, height: 40)

                                    VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                                        Text(scopeTitle)
                                            .font(FinFlowFont.label)
                                            .foregroundStyle(FinFlowColor.ink)
                                        Text("点按切换总预算或支出分类")
                                            .font(FinFlowFont.caption)
                                            .foregroundStyle(FinFlowColor.textSecondary)
                                    }

                                    Spacer(minLength: FinFlowLayout.tightSpacing)

                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(FinFlowColor.textTertiary)
                                }
                                .padding(FinFlowLayout.groupSpacing)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .ffInputCard()
                            }
                            .accessibilityLabel("预算范围，当前：\(scopeTitle)")
                            .accessibilityIdentifier("budget.scope")
                        }
                    }

                    VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                        Text("每月上限")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                            .padding(.leading, 2)

                        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                            HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                                Text("¥")
                                    .font(.system(size: 20, weight: .medium))
                                    .foregroundStyle(FinFlowColor.textSecondary)
                                TextField("0.00", text: $amountText)
                                    .font(.system(size: 34, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(FinFlowColor.ink)
                                    .keyboardType(.decimalPad)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .accessibilityIdentifier("budget.amount")
                            }

                            Text(
                                isEditing
                                    ? "修改金额会立即影响该预算的进度与历史。"
                                    : "预算从 \(FinFlowFormat.monthYearTitle(targetMonthStart, calendar: calendar)) 起生效，之后每月沿用。"
                            )
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textTertiary)
                        }
                        .padding(FinFlowLayout.groupSpacing)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .ffInputCard()
                    }

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowSpacing.md)
                .padding(.bottom, FinFlowSpacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(FinFlowColor.background.ignoresSafeArea())
            .navigationTitle(isEditing ? "编辑预算" : "设置预算")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") { save() }
                        .disabled(amountDecimal == nil)
                        .accessibilityIdentifier("budget.save")
                }
            }
            .onChange(of: amountText) { _, newValue in
                let sanitised = FinFlowFormat.sanitizeAmountInput(newValue)
                if sanitised != newValue {
                    amountText = sanitised
                }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(32)
            .presentationBackground(FinFlowColor.background)
        }
    }

    private static func editableAmountText(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSDecimalNumber(decimal: amount)) ?? amount.description
    }

    private func save() {
        guard let amount = amountDecimal else { return }
        let scopeID = selectedCategoryID

        switch target {
        case .edit(let budget):
            budget.amount = amount

        case .new:
            let active = FinanceCalculator.activeBudgets(
                budgets,
                forMonthContaining: targetMonthStart,
                calendar: calendar
            )
            if let existing = active.first(where: { $0.category?.id == scopeID }) {
                existing.amount = amount
            } else {
                let budget = Budget(
                    amount: amount,
                    startMonth: targetMonthStart,
                    category: selectedCategory
                )
                modelContext.insert(budget)
            }
        }

        do {
            try modelContext.save()
            FinFlowHaptics.success()
            dismiss()
        } catch {
            modelContext.rollback()
            errorMessage = "保存预算失败，请稍后重试。"
        }
    }
}
