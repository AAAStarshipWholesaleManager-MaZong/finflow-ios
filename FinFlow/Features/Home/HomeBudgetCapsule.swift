import SwiftData
import SwiftUI

/// Home budget entry point. Collapsed it is a compact capsule; tapping it
/// morphs the same surface into a budget panel with a high-damping spring
/// (`FFFluidPanel`). It also surfaces near-limit / exceeded alerts.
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
        .accessibilityIdentifier("home.budgetCapsule")
    }

    // MARK: Collapsed

    private func collapsed(snapshot: BudgetSnapshot?) -> some View {
        Button {
            FinFlowHaptics.light()
            withAnimation(reduceMotion ? nil : FinFlowMotion.fluid) {
                isExpanded = true
            }
        } label: {
            HStack(spacing: FinFlowLayout.groupSpacing) {
                Image(systemName: "gauge.with.dots.needle.33percent")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(snapshot.map { tint(for: $0.status) } ?? FinFlowColor.brandInk)
                    .frame(width: 32, height: 32)
                    .background(
                        Circle().fill(
                            (snapshot.map { tint(for: $0.status) } ?? FinFlowColor.brand).opacity(0.12)
                        )
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text("本月预算")
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    Text(collapsedSubtitle(snapshot))
                        .font(FinFlowFont.caption)
                        .foregroundStyle(
                            snapshot?.status == .exceeded
                                ? FinFlowColor.expense
                                : FinFlowColor.textSecondary
                        )
                        .lineLimit(1)
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                Image(systemName: "chevron.up")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .frame(height: 54)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.985, pressedOpacity: 0.9))
        .accessibilityHint("展开本月预算概览")
        .accessibilityIdentifier("home.budgetCapsule.toggle")
    }

    private func collapsedSubtitle(_ snapshot: BudgetSnapshot?) -> String {
        guard let snapshot else { return "还没有设置预算 · 点按设置" }
        let percent = FinFlowFormat.percent(max(snapshot.ratio, 0), fractionDigits: 0)
        if snapshot.remaining >= 0 {
            return "已用 \(percent) · 剩余 \(FinFlowFormat.money(snapshot.remaining))"
        }
        return "已用 \(percent) · 超支 \(FinFlowFormat.money(-snapshot.remaining))"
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
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    Text("实际支出实时对照预算上限")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                if let snapshot {
                    statusChip(snapshot.status)
                }

                Button {
                    FinFlowHaptics.light()
                    withAnimation(reduceMotion ? nil : FinFlowMotion.fluid) {
                        isExpanded = false
                    }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(FinFlowColor.surfaceMuted))
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.90))
                .accessibilityLabel("收起预算面板")
            }

            if let snapshot {
                HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.tightSpacing) {
                    MoneyText(
                        amount: snapshot.spent,
                        sign: .none,
                        font: .system(size: 28, weight: .bold, design: .rounded),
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

                progressBar(progress: snapshot.progress, tint: tint(for: snapshot.status))

                Text(snapshot.remaining >= 0
                    ? "本月还可使用 \(FinFlowFormat.money(snapshot.remaining))"
                    : "已超出预算 \(FinFlowFormat.money(-snapshot.remaining))，接下来可以留意支出节奏。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(snapshot.remaining >= 0 ? FinFlowColor.textSecondary : FinFlowColor.expense)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("还没有设置预算。设置后可以在这里看到总预算、分类预警和剩余额度。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("本月已支出 \(FinFlowFormat.money(totalExpense))")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
            }

            if !alerts.isEmpty {
                FinFlowDivider()
                VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                    ForEach(alerts.prefix(3)) { alert in
                        HStack(spacing: FinFlowLayout.tightSpacing) {
                            Image(systemName: alert.icon)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(alert.tint)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(alert.tint.opacity(0.12)))

                            Text(alert.name)
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.ink)

                            Text(alert.status.title)
                                .font(FinFlowFont.caption)
                                .foregroundStyle(tint(for: alert.status))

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
                HStack(spacing: FinFlowLayout.tightSpacing) {
                    Text("管理预算")
                        .font(.system(size: 14, weight: .semibold))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(FinFlowColor.brandInk)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .background(
                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        .fill(FinFlowColor.brand.opacity(0.11))
                )
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97))
            .accessibilityIdentifier("home.budgetCapsule.manage")
        }
        .padding(FinFlowLayout.pageHorizontal)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Pieces and data

    private func progressBar(progress: Double, tint: Color) -> some View {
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

    private func statusChip(_ status: BudgetStatus) -> some View {
        let color = tint(for: status)
        return HStack(spacing: FinFlowLayout.microSpacing) {
            Image(systemName: status.symbolName)
                .font(.system(size: 9, weight: .bold))
            Text(status.title)
                .font(FinFlowFont.caption)
                .fontWeight(.semibold)
        }
        .foregroundStyle(color)
        .padding(.horizontal, FinFlowLayout.tightSpacing)
        .padding(.vertical, 5)
        .background(Capsule(style: .continuous).fill(color.opacity(0.11)))
    }

    private func tint(for status: BudgetStatus) -> Color {
        switch status {
        case .onTrack: FinFlowColor.brand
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
                tint: Color(hexString: category.colorHex),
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
    let tint: Color
    let status: BudgetStatus
    let snapshot: BudgetSnapshot
}
