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
                FinFlowColor.groupedBackground.ignoresSafeArea()

                List {
                    Section {
                        monthNavigator
                    }
                    .listRowBackground(Color.clear)

                    Section {
                        overallSection
                    } header: {
                        HStack(alignment: .firstTextBaseline) {
                            Text("总预算")
                            Spacer()
                            if let overall = activeBudgets.first(where: { $0.category == nil }) {
                                Button("编辑") {
                                    FinFlowHaptics.selection()
                                    editorTarget = .edit(overall)
                                }
                                .font(FinFlowFont.caption)
                                .accessibilityIdentifier("budgets.editOverall")
                            }
                        }
                    }

                    Section {
                        if categoryBudgets.isEmpty {
                            Text("还没有分类预算。可以为餐饮、购物等单独设定上限。")
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textSecondary)
                                .padding(.vertical, FinFlowLayout.tightSpacing)
                        } else {
                            ForEach(categoryBudgets) { budget in
                                categoryBudgetRow(budget, bounds: monthBounds)
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button(role: .destructive) {
                                            pendingDelete = budget
                                        } label: {
                                            Label("删除", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                    } header: {
                        HStack(alignment: .firstTextBaseline) {
                            Text("分类预算")
                            Spacer()
                            Button {
                                FinFlowHaptics.selection()
                                editorTarget = .new
                            } label: {
                                Label("添加", systemImage: "plus")
                            }
                            .font(FinFlowFont.caption)
                            .accessibilityIdentifier("budgets.addCategory")
                        }
                    }

                    Section {
                        historySection
                    } header: {
                        Text("近 6 个月")
                    } footer: {
                        Text("柱形为实际支出，虚线为当月生效的总预算。")
                    }

                    Section {
                        privacyFootnote
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    addButton
                        .padding(.horizontal, FinFlowLayout.pageHorizontal)
                        .padding(.top, FinFlowLayout.tightSpacing)
                        .padding(.bottom, FinFlowLayout.navigationBottomGap)
                        .background(FinFlowColor.groupedBackground)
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
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("上个月")

            Text(FinFlowFormat.monthYearTitle(anchorMonth, calendar: calendar))
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.ink)
                .frame(minWidth: 104)
                .accessibilityIdentifier("budgets.monthTitle")

            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("下个月")

            Spacer(minLength: FinFlowLayout.tightSpacing)

            if !calendar.isDate(anchorMonth, equalTo: now, toGranularity: .month) {
                Button("回到本月") {
                    FinFlowHaptics.selection()
                    withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                        anchorMonth = now
                    }
                }
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.brandInk)
            }
        }
        .padding(.vertical, FinFlowLayout.microSpacing)
    }

    // MARK: Overall budget

    @ViewBuilder
    private var overallSection: some View {
        let bounds = monthBounds
        let overall = activeBudgets.first { $0.category == nil }
        let totalExpense = FinanceCalculator.expenseTotal(
            transactions: transactions,
            start: bounds.start,
            end: bounds.end
        )

        if let overall {
            let snapshot = FinanceCalculator.budgetSnapshot(limit: overall.amount, spent: totalExpense)

            VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                HStack(alignment: .firstTextBaseline) {
                    Text("已用")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Spacer()
                    Text(snapshot.status.title)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(statusTint(snapshot.status))
                        .accessibilityLabel("预算状态：\(snapshot.status.title)")
                }

                MoneyText(
                    amount: snapshot.spent,
                    sign: .none,
                    font: FinFlowFont.amountLarge,
                    color: FinFlowColor.ink
                )
                .accessibilityIdentifier("budgets.overallSpent")

                FFProgressBar(progress: snapshot.progress, tint: statusTint(snapshot.status), height: 6)

                HStack(alignment: .firstTextBaseline) {
                    Text("预算 \(FinFlowFormat.money(snapshot.limit))")
                    Spacer()
                    Text(snapshot.remaining >= 0
                        ? "剩余 \(FinFlowFormat.money(snapshot.remaining))"
                        : "超支 \(FinFlowFormat.money(-snapshot.remaining))")
                        .foregroundStyle(snapshot.remaining >= 0 ? FinFlowColor.textSecondary : FinFlowColor.expense)
                }
                .font(FinFlowFont.caption)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.textSecondary)

                Text("已使用 \(FinFlowFormat.percent(max(snapshot.ratio, 0), fractionDigits: 0))")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }
            .padding(.vertical, FinFlowLayout.tightSpacing)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("budgets.overallCard")
        } else {
            VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                Text("还没有总预算")
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                Text("设定每月总支出上限后，接近或超过上限时会在这里提示。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("设置总预算") {
                    FinFlowHaptics.selection()
                    editorTarget = .new
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
                .tint(FinFlowColor.brandInk)
                .accessibilityIdentifier("budgets.setOverall")
            }
            .padding(.vertical, FinFlowLayout.tightSpacing)
        }
    }

    // MARK: Category budgets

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

        return Button {
            FinFlowHaptics.selection()
            editorTarget = .edit(budget)
        } label: {
            VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                HStack(spacing: FinFlowLayout.groupSpacing) {
                    Image(systemName: category?.icon ?? "questionmark.circle")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(width: 22)

                    VStack(alignment: .leading, spacing: 2) {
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

                    Text(snapshot.status.title)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(statusTint(snapshot.status))
                }

                FFProgressBar(progress: snapshot.progress, tint: statusTint(snapshot.status))

                HStack(alignment: .firstTextBaseline) {
                    Text("已使用 \(FinFlowFormat.percent(max(snapshot.ratio, 0), fractionDigits: 0))")
                    Spacer()
                    Text(snapshot.remaining >= 0
                        ? "剩余 \(FinFlowFormat.money(snapshot.remaining))"
                        : "超支 \(FinFlowFormat.money(-snapshot.remaining))")
                        .foregroundStyle(snapshot.remaining >= 0 ? FinFlowColor.textSecondary : FinFlowColor.expense)
                }
                .font(FinFlowFont.caption)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.textSecondary)
            }
            .padding(.vertical, FinFlowLayout.microSpacing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .contain)
    }

    // MARK: History

    @ViewBuilder
    private var historySection: some View {
        let history = FinanceCalculator.monthlyBudgetHistory(
            budgets: budgets,
            transactions: transactions,
            months: 6,
            endingAt: anchorMonth,
            calendar: calendar
        )

        if history.contains(where: { $0.budget != nil }) {
            Chart(history) { point in
                BarMark(
                    x: .value("月份", FinFlowFormat.monthTitle(point.monthStart, calendar: calendar)),
                    y: .value("支出", NSDecimalNumber(decimal: point.spent).doubleValue)
                )
                .foregroundStyle(FinFlowColor.chartExpense)
                .cornerRadius(2)

                if let budget = point.budget {
                    LineMark(
                        x: .value("月份", FinFlowFormat.monthTitle(point.monthStart, calendar: calendar)),
                        y: .value("预算", NSDecimalNumber(decimal: budget).doubleValue)
                    )
                    .foregroundStyle(FinFlowColor.chartNeutral)
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                    .interpolationMethod(.monotone)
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
            .frame(height: 140)
            .accessibilityLabel("近 6 个月预算与支出对比图")
        } else {
            Text("还没有生效的总预算。设置后这里会显示每月支出与预算的对比。")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }

        if !history.isEmpty {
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
            stateText = snapshot.status.title
            stateTint = statusTint(snapshot.status)
        } else {
            stateText = "未设置"
            stateTint = FinFlowColor.textSecondary
        }

        return HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.groupSpacing) {
            Text(label)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .frame(width: 86, alignment: .leading)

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
        .padding(.vertical, FinFlowLayout.tightSpacing)
    }

    // MARK: Shared pieces

    private func statusTint(_ status: BudgetStatus) -> Color {
        switch status {
        case .onTrack: FinFlowColor.brandInk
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
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.onBrand)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(FinFlowColor.brand)
        .accessibilityIdentifier("budgets.add")
    }

    private var privacyFootnote: some View {
        HStack(spacing: FinFlowLayout.tightSpacing) {
            Image(systemName: "lock")
                .font(.system(size: 11, weight: .regular))
            Text("预算只根据本机账单计算，不连接银行账户。")
                .font(FinFlowFont.caption)
        }
        .foregroundStyle(FinFlowColor.textTertiary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, FinFlowLayout.tightSpacing)
        .accessibilityElement(children: .combine)
    }

    // MARK: Derived data

    private var monthBounds: (start: Date, end: Date) {
        FinanceCalculator.monthBounds(containing: anchorMonth, calendar: calendar)
    }

    private var activeBudgets: [Budget] {
        FinanceCalculator.activeBudgets(budgets, forMonthContaining: anchorMonth, calendar: calendar)
    }

    private var categoryBudgets: [Budget] {
        activeBudgets.filter { $0.category != nil }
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
            Form {
                Section {
                    if isEditing {
                        LabeledContent("范围", value: scopeTitle)
                    } else {
                        Picker("预算范围", selection: $selectedCategoryID) {
                            Text("总预算").tag(UUID?.none)
                            ForEach(expenseCategories) { category in
                                Text(category.name).tag(Optional(category.id))
                            }
                        }
                        .accessibilityIdentifier("budget.scope")
                    }
                } header: {
                    Text("预算范围")
                } footer: {
                    Text(isEditing
                        ? "范围在创建后不可更改。"
                        : "预算从 \(FinFlowFormat.monthYearTitle(targetMonthStart, calendar: calendar)) 起生效，之后每月沿用。")
                }

                Section {
                    HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                        Text("¥")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(FinFlowColor.textSecondary)
                        TextField("0.00", text: $amountText)
                            .font(.system(size: 34, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(FinFlowColor.ink)
                            .keyboardType(.decimalPad)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("budget.amount")
                    }
                } header: {
                    Text("每月上限")
                } footer: {
                    Text(isEditing
                        ? "修改金额会立即影响该预算的进度与历史。"
                        : "预算从 \(FinFlowFormat.monthYearTitle(targetMonthStart, calendar: calendar)) 起生效。")
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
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
            .presentationCornerRadius(24)
            .presentationBackground(FinFlowColor.groupedBackground)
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
