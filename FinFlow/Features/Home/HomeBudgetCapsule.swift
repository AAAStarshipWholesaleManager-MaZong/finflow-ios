import SwiftData
import SwiftUI

/// Home budget section. Collapsed it is a quiet inset row with a slim progress
/// bar; tapping expands the same surface into a details panel via the existing
/// high-damping fluid transition.
struct HomeBudgetCapsule: View {
    let budgets: [Budget]
    let transactions: [Transaction]
    let month: Date
    let onManage: () -> Void

    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var calendar: Calendar { .current }

    var body: some View {
        let bounds = FinanceCalculator.monthBounds(containing: month, calendar: calendar)
        let active = FinanceCalculator.activeBudgets(budgets, forMonthContaining: month, calendar: calendar)
        let overall = active.first { $0.category == nil }
        let totalExpense = FinanceCalculator.expenseTotal(
            transactions: transactions,
            start: bounds.start,
            end: bounds.end
        )
        let snapshot = overall.map {
            FinanceCalculator.budgetSnapshot(limit: $0.amount, spent: totalExpense)
        }
        let alerts = makeCategoryAlerts(active: active, bounds: bounds)

        FFFluidPanel(isExpanded: $isExpanded) {
            collapsed(snapshot: snapshot)
        } expanded: {
            expanded(
                snapshot: snapshot,
                totalExpense: totalExpense,
                alerts: alerts
            )
        }
    }

    // MARK: Collapsed

    private func collapsed(snapshot: BudgetSnapshot?) -> some View {
        Button {
            FinFlowHaptics.light()
            withAnimation(reduceMotion ? nil : FinFlowMotion.fluid) {
                isExpanded = true
            }
        } label: {
            VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                    Text("本月预算")
                        .font(FinFlowFont.strong)
                        .foregroundStyle(FinFlowColor.ink)

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    if let snapshot {
                        Text("已用 \(FinFlowFormat.percent(max(snapshot.ratio, 0), fractionDigits: 0))")
                            .font(FinFlowFont.caption)
                            .monospacedDigit()
                            .foregroundStyle(statusColor(snapshot.status))
                    } else {
                        Text("未设置")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                    }

                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(FinFlowColor.textTertiary)
                }

                if let snapshot {
                    FFProgressBar(progress: snapshot.progress, tint: statusColor(snapshot.status))
                    HStack(alignment: .firstTextBaseline) {
                        Text(snapshot.remaining >= 0
                            ? "剩余 \(FinFlowFormat.money(snapshot.remaining))"
                            : "超支 \(FinFlowFormat.money(-snapshot.remaining))")
                            .foregroundStyle(snapshot.remaining >= 0 ? FinFlowColor.textSecondary : FinFlowColor.expense)
                        Spacer()
                        Text("预算 \(FinFlowFormat.money(snapshot.limit))")
                            .foregroundStyle(FinFlowColor.textSecondary)
                    }
                    .font(FinFlowFont.caption)
                    .monospacedDigit()
                } else {
                    Text("设置月度上限后，这里会显示使用进度和剩余额度")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .padding(.vertical, FinFlowLayout.groupSpacing)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.99, pressedOpacity: 0.88))
        .accessibilityHint("展开本月预算详情")
        .accessibilityIdentifier("home.budgetCapsule.toggle")
    }

    // MARK: Expanded

    private func expanded(
        snapshot: BudgetSnapshot?,
        totalExpense: Decimal,
        alerts: [CategoryBudgetAlert]
    ) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(alignment: .center, spacing: FinFlowLayout.groupSpacing) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("本月预算")
                        .font(FinFlowFont.strong)
                        .foregroundStyle(FinFlowColor.ink)
                    Text("实际支出与预算上限")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                if let snapshot {
                    Text(snapshot.status.title)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(statusColor(snapshot.status))
                }

                Button {
                    FinFlowHaptics.light()
                    withAnimation(reduceMotion ? nil : FinFlowMotion.fluid) {
                        isExpanded = false
                    }
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.90))
                .accessibilityLabel("收起预算面板")
            }

            if let snapshot {
                HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                    MoneyText(
                        amount: snapshot.spent,
                        sign: .none,
                        font: .system(size: 28, weight: .semibold),
                        color: FinFlowColor.ink
                    )
                    Text("/ \(FinFlowFormat.money(snapshot.limit))")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Spacer(minLength: FinFlowLayout.tightSpacing)
                    Text("已用 \(FinFlowFormat.percent(max(snapshot.ratio, 0), fractionDigits: 0))")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }

                FFProgressBar(progress: snapshot.progress, tint: statusColor(snapshot.status))

                Text(snapshot.remaining >= 0
                    ? "本月还可使用 \(FinFlowFormat.money(snapshot.remaining))"
                    : "已超出预算 \(FinFlowFormat.money(-snapshot.remaining))")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(snapshot.remaining >= 0 ? FinFlowColor.textSecondary : FinFlowColor.expense)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("还没有设置预算。设置后可以查看总预算、分类提醒和剩余额度。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("本月已支出 \(FinFlowFormat.money(totalExpense))")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            if !alerts.isEmpty {
                FinFlowDivider()
                VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                    ForEach(alerts.prefix(3)) { alert in
                        HStack(spacing: FinFlowLayout.tightSpacing) {
                            Image(systemName: alert.icon)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(FinFlowColor.textSecondary)
                                .frame(width: 20)

                            Text(alert.name)
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.ink)

                            Text(alert.status.title)
                                .font(FinFlowFont.caption)
                                .foregroundStyle(statusColor(alert.status))

                            Spacer(minLength: FinFlowLayout.tightSpacing)

                            Text("\(FinFlowFormat.money(alert.snapshot.spent)) / \(FinFlowFormat.money(alert.snapshot.limit))")
                                .font(FinFlowFont.caption)
                                .monospacedDigit()
                                .foregroundStyle(FinFlowColor.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }
            }

            Button {
                FinFlowHaptics.selection()
                onManage()
            } label: {
                Label("管理预算", systemImage: "slider.horizontal.3")
                    .font(FinFlowFont.strong)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .tint(FinFlowColor.brandInk)
            .accessibilityIdentifier("home.budgetCapsule.manage")
        }
        .padding(FinFlowLayout.pageHorizontal)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func statusColor(_ status: BudgetStatus) -> Color {
        switch status {
        case .onTrack: FinFlowColor.brandInk
        case .nearLimit: FinFlowColor.warning
        case .exceeded: FinFlowColor.expense
        }
    }

    private func makeCategoryAlerts(
        active: [Budget],
        bounds: (start: Date, end: Date)
    ) -> [CategoryBudgetAlert] {
        active.compactMap { budget in
            guard let category = budget.category else { return nil }
            let spent = FinanceCalculator.categoryExpense(
                transactions: transactions,
                categoryID: category.id,
                start: bounds.start,
                end: bounds.end
            )
            let snapshot = FinanceCalculator.budgetSnapshot(limit: budget.amount, spent: spent)
            guard snapshot.status != .onTrack else { return nil }
            return CategoryBudgetAlert(
                id: budget.id,
                name: category.name,
                icon: category.icon,
                status: snapshot.status,
                snapshot: snapshot
            )
        }
        .sorted { lhs, rhs in
            if lhs.status != rhs.status { return lhs.status == .exceeded }
            return lhs.snapshot.ratio > rhs.snapshot.ratio
        }
    }
}

private struct CategoryBudgetAlert: Identifiable {
    let id: UUID
    let name: String
    let icon: String
    let status: BudgetStatus
    let snapshot: BudgetSnapshot
}
