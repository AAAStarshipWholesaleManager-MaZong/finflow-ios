import SwiftData
import SwiftUI

private enum SavingsGoalEditorTarget: Identifiable {
    case new
    case edit(SavingsGoal)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let goal): "edit-\(goal.id.uuidString)"
        }
    }
}

/// Savings goals are a planning layer on top of the local ledger. Updating the
/// saved amount never moves money between accounts, so ledger totals stay pure.
struct SavingsGoalsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \SavingsGoal.createdAt, order: .reverse) private var goals: [SavingsGoal]

    @AppStorage("finflow.hideAmounts") private var hideAmounts = false
    @State private var editorTarget: SavingsGoalEditorTarget?
    @State private var pendingDelete: SavingsGoal?
    @State private var errorMessage: String?
    @State private var now = Date()

    private var calendar: Calendar { .current }

    private var summary: SavingsGoalSummary {
        FinanceCalculator.savingsGoalSummary(goals)
    }

    private var activeGoals: [SavingsGoal] {
        goals.filter { !snapshot(for: $0).isCompleted }
    }

    private var completedGoals: [SavingsGoal] {
        goals.filter { snapshot(for: $0).isCompleted }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowColor.groupedBackground.ignoresSafeArea()

                List {
                    if goals.isEmpty {
                        Section {
                            emptyState
                                .listRowBackground(FinFlowColor.groupedSurface)
                        }
                    } else {
                        Section {
                            summaryRow
                        } header: {
                            Text("总览")
                        }

                        if !activeGoals.isEmpty {
                            Section {
                                ForEach(activeGoals) { goal in
                                    goalRow(goal)
                                }
                            } header: {
                                HStack(alignment: .firstTextBaseline) {
                                    Text("进行中")
                                    Spacer()
                                    Text("\(activeGoals.count) 个")
                                        .font(FinFlowFont.caption)
                                        .foregroundStyle(FinFlowColor.textSecondary)
                                }
                            }
                        }

                        if !completedGoals.isEmpty {
                            Section {
                                ForEach(completedGoals) { goal in
                                    goalRow(goal)
                                }
                            } header: {
                                HStack(alignment: .firstTextBaseline) {
                                    Text("已达成")
                                    Spacer()
                                    Text("\(completedGoals.count) 个")
                                        .font(FinFlowFont.caption)
                                        .foregroundStyle(FinFlowColor.textSecondary)
                                }
                            }
                        }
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
            .navigationTitle("储蓄目标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(item: $editorTarget) { target in
                SavingsGoalEditorSheet(target: target)
            }
            .confirmationDialog(
                "删除这个储蓄目标？",
                isPresented: Binding(
                    get: { pendingDelete != nil },
                    set: { if !$0 { pendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let goal = pendingDelete {
                    Button("删除目标", role: .destructive) {
                        deleteGoal(goal)
                    }
                }
                Button("取消", role: .cancel) { pendingDelete = nil }
            } message: {
                Text("只会删除这条目标记录，不影响账单、账户和预算。")
            }
            .alert("操作失败", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .environment(\.finFlowHideAmounts, hideAmounts)
        }
        .onAppear {
            now = .now
        }
    }

    // MARK: Overview

    private var summaryRow: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text("已存总额")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Spacer()
                Text("已完成 \(summary.completedCount) / \(summary.count)")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            MoneyText(
                amount: summary.totalSaved,
                sign: .none,
                font: FinFlowFont.amountLarge,
                color: FinFlowColor.ink
            )

            Text("目标总额 \(FinFlowFormat.money(summary.totalTarget, masked: hideAmounts))")
                .font(FinFlowFont.caption)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.textSecondary)

            FFProgressBar(progress: summary.progress, tint: FinFlowColor.brand, height: 6)

            if summary.remaining > 0 {
                Text("还差 \(FinFlowFormat.money(summary.remaining, masked: hideAmounts))")
                    .font(FinFlowFont.caption)
                    .monospacedDigit()
                    .foregroundStyle(FinFlowColor.textSecondary)
            } else {
                Text("所有目标都已达成")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.brandInk)
            }
        }
        .padding(.vertical, FinFlowLayout.tightSpacing)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("goals.summary")
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            Text("还没有储蓄目标")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
            Text("为目标设定金额和时间，把想攒的钱变成看得见的进度。")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, FinFlowLayout.tightSpacing)
    }

    // MARK: Goal rows

    private func goalRow(_ goal: SavingsGoal) -> some View {
        let goalSnapshot = snapshot(for: goal)
        let monthlyLabel = monthlyLabel(for: goal, snapshot: goalSnapshot)

        return Button {
            FinFlowHaptics.selection()
            editorTarget = .edit(goal)
        } label: {
            VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                HStack(spacing: FinFlowLayout.groupSpacing) {
                    Image(systemName: goal.icon)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(width: 22)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(goal.name)
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.ink)
                            .lineLimit(1)
                        Text(subtitle(for: goal, snapshot: goalSnapshot))
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    Text(goalSnapshot.isCompleted
                        ? "已达成"
                        : FinFlowFormat.percent(max(goalSnapshot.ratio, 0), fractionDigits: 0))
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(goalSnapshot.isCompleted ? FinFlowColor.brandInk : FinFlowColor.textSecondary)
                }

                FFProgressBar(
                    progress: goalSnapshot.progress,
                    tint: goalSnapshot.isCompleted ? FinFlowColor.brandInk : FinFlowColor.brand
                )

                HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.microSpacing) {
                    Text("已存")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    MoneyText(
                        amount: goalSnapshot.saved,
                        sign: .none,
                        font: FinFlowFont.caption,
                        color: FinFlowColor.ink
                    )
                    Text("/ \(FinFlowFormat.money(goalSnapshot.target, masked: hideAmounts))")
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    Text(monthlyLabel)
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.vertical, FinFlowLayout.microSpacing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                pendingDelete = goal
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("goals.row")
    }

    private var privacyFootnote: some View {
        HStack(spacing: FinFlowLayout.tightSpacing) {
            Image(systemName: "lock")
                .font(.system(size: 11, weight: .regular))
            Text("目标金额只保存在本机，不会移动账户资金，也不连接银行。")
                .font(FinFlowFont.caption)
        }
        .foregroundStyle(FinFlowColor.textTertiary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, FinFlowLayout.tightSpacing)
        .accessibilityElement(children: .combine)
    }

    private var addButton: some View {
        Button {
            FinFlowHaptics.selection()
            editorTarget = .new
        } label: {
            Label("新建目标", systemImage: "plus")
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.onBrand)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(FinFlowColor.brand)
        .accessibilityIdentifier("goals.add")
    }

    // MARK: Derived values

    private func snapshot(for goal: SavingsGoal) -> SavingsGoalSnapshot {
        FinanceCalculator.savingsGoalSnapshot(
            target: goal.targetAmount,
            saved: goal.savedAmount,
            targetDate: goal.targetDate,
            now: now,
            calendar: calendar
        )
    }

    private func subtitle(for goal: SavingsGoal, snapshot: SavingsGoalSnapshot) -> String {
        if snapshot.isCompleted {
            return "已达成目标"
        }
        guard let targetDate = goal.targetDate else {
            return "未设目标日期"
        }
        if calendar.startOfDay(for: targetDate) < calendar.startOfDay(for: now) {
            return "已到期 · \(FinFlowFormat.monthYearTitle(targetDate, calendar: calendar))"
        }
        return "目标日期 \(FinFlowFormat.monthYearTitle(targetDate, calendar: calendar))"
    }

    private func monthlyLabel(for goal: SavingsGoal, snapshot: SavingsGoalSnapshot) -> String {
        if snapshot.isCompleted {
            return "完成"
        }
        if let monthly = snapshot.monthlyNeeded,
           let targetDate = goal.targetDate,
           calendar.startOfDay(for: targetDate) >= calendar.startOfDay(for: now) {
            return "每月约 \(FinFlowFormat.money(monthly, masked: hideAmounts))"
        }
        return "还差 \(FinFlowFormat.money(snapshot.remaining, masked: hideAmounts))"
    }

    // MARK: Actions

    private func deleteGoal(_ goal: SavingsGoal) {
        modelContext.delete(goal)
        do {
            try modelContext.save()
            FinFlowHaptics.success()
            pendingDelete = nil
        } catch {
            modelContext.rollback()
            errorMessage = "删除储蓄目标失败，请稍后重试。"
        }
    }
}

// MARK: - Goal editor

private struct SavingsGoalEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let target: SavingsGoalEditorTarget

    @State private var name: String
    @State private var targetText: String
    @State private var savedText: String
    @State private var icon: String
    @State private var hasTargetDate: Bool
    @State private var targetDate: Date
    @State private var note: String
    @State private var errorMessage: String?

    private static let iconChoices: [String] = [
        "target",
        "airplane",
        "shield.lefthalf.filled",
        "laptopcomputer",
        "house.fill",
        "car.fill",
        "gift.fill",
        "graduationcap.fill",
        "heart.fill",
        "banknote.fill"
    ]

    init(target: SavingsGoalEditorTarget) {
        self.target = target
        let defaultDate = Calendar.current.date(byAdding: .month, value: 6, to: .now) ?? .now
        switch target {
        case .new:
            _name = State(initialValue: "")
            _targetText = State(initialValue: "")
            _savedText = State(initialValue: "")
            _icon = State(initialValue: "target")
            _hasTargetDate = State(initialValue: false)
            _targetDate = State(initialValue: defaultDate)
            _note = State(initialValue: "")
        case .edit(let goal):
            _name = State(initialValue: goal.name)
            _targetText = State(initialValue: Self.editableAmountText(goal.targetAmount))
            _savedText = State(initialValue: Self.editableAmountText(goal.savedAmount))
            _icon = State(initialValue: goal.icon)
            _hasTargetDate = State(initialValue: goal.targetDate != nil)
            _targetDate = State(initialValue: goal.targetDate ?? defaultDate)
            _note = State(initialValue: goal.note)
        }
    }

    private var isEditing: Bool {
        if case .edit = target { return true }
        return false
    }

    private var targetDecimal: Decimal? {
        guard let value = FinFlowFormat.parseAmount(targetText), value > 0 else { return nil }
        return value
    }

    private var savedDecimal: Decimal? {
        if savedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .zero
        }
        guard let value = FinFlowFormat.parseAmount(savedText), value >= 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && targetDecimal != nil
            && savedDecimal != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("目标名称", text: $name)
                        .accessibilityIdentifier("goal.name")
                    iconPicker
                } header: {
                    Text("目标")
                }

                Section {
                    HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                        Text("¥")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(FinFlowColor.textSecondary)
                        TextField("目标金额", text: $targetText)
                            .font(.system(size: 30, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(FinFlowColor.ink)
                            .keyboardType(.decimalPad)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("goal.target")
                    }

                    HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                        Text("¥")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(FinFlowColor.textSecondary)
                        TextField("已存金额（可留空）", text: $savedText)
                            .font(FinFlowFont.label)
                            .monospacedDigit()
                            .foregroundStyle(FinFlowColor.ink)
                            .keyboardType(.decimalPad)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("goal.saved")
                    }
                } header: {
                    Text("金额")
                } footer: {
                    Text("已存金额是手动记录的规划数字，不会改变账户余额或账单。")
                }

                Section {
                    Toggle("设置目标日期", isOn: $hasTargetDate)
                        .accessibilityIdentifier("goal.targetDateToggle")
                    if hasTargetDate {
                        DatePicker("目标日期", selection: $targetDate, displayedComponents: .date)
                            .accessibilityIdentifier("goal.targetDate")
                    }
                } header: {
                    Text("时间")
                } footer: {
                    Text(hasTargetDate
                        ? "会按剩余月份估算每月需要存下的金额。"
                        : "不设日期也可以，进度仍会按已存金额计算。")
                }

                Section("备注") {
                    TextField("可选", text: $note, axis: .vertical)
                        .lineLimit(1...4)
                        .accessibilityIdentifier("goal.note")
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
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isEditing ? "编辑目标" : "新建目标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .accessibilityIdentifier("goal.cancel")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") { save() }
                        .disabled(!canSave)
                        .accessibilityIdentifier("goal.save")
                }
            }
            .onChange(of: targetText) { _, newValue in
                let sanitised = FinFlowFormat.sanitizeAmountInput(newValue)
                if sanitised != newValue {
                    targetText = sanitised
                }
            }
            .onChange(of: savedText) { _, newValue in
                let sanitised = FinFlowFormat.sanitizeAmountInput(newValue)
                if sanitised != newValue {
                    savedText = sanitised
                }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(24)
            .presentationBackground(FinFlowColor.groupedBackground)
        }
    }

    private var iconPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: FinFlowLayout.tightSpacing) {
                ForEach(Self.iconChoices, id: \.self) { symbol in
                    let selected = icon == symbol
                    Button {
                        FinFlowHaptics.selection()
                        icon = symbol
                    } label: {
                        Image(systemName: symbol)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(selected ? FinFlowColor.brandInk : FinFlowColor.textSecondary)
                            .frame(width: 40, height: 40)
                            .background(
                                RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                    .fill(selected ? FinFlowColor.brand.opacity(0.14) : FinFlowColor.surfaceMuted)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                    .stroke(selected ? FinFlowColor.brand.opacity(0.55) : Color.clear, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("目标图标")
                }
            }
            .padding(.vertical, FinFlowLayout.microSpacing)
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
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty,
              let targetAmount = targetDecimal,
              let savedAmount = savedDecimal else { return }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let selectedDate = hasTargetDate ? targetDate : nil

        switch target {
        case .new:
            let goal = SavingsGoal(
                name: trimmedName,
                targetAmount: targetAmount,
                savedAmount: savedAmount,
                targetDate: selectedDate,
                icon: icon,
                note: trimmedNote
            )
            modelContext.insert(goal)

        case .edit(let goal):
            goal.name = trimmedName
            goal.targetAmount = targetAmount
            goal.savedAmount = savedAmount
            goal.targetDate = selectedDate
            goal.icon = icon
            goal.note = trimmedNote
        }

        do {
            try modelContext.save()
            FinFlowHaptics.success()
            dismiss()
        } catch {
            modelContext.rollback()
            errorMessage = "保存储蓄目标失败，请稍后重试。"
        }
    }
}
