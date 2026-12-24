import SwiftUI

/// Compact goal progress on Home. It stays quiet: one section, at most two
/// goals, no coloured cards. Tapping any row opens the full goals sheet.
struct HomeGoalSection: View {
    let goals: [SavingsGoal]
    let now: Date
    let onManage: () -> Void

    @Environment(\.finFlowHideAmounts) private var hideAmounts

    private var summary: SavingsGoalSummary {
        FinanceCalculator.savingsGoalSummary(goals)
    }

    private var featuredGoals: [SavingsGoal] {
        let active = goals.filter { !snapshot(for: $0).isCompleted }
        let completed = goals.filter { snapshot(for: $0).isCompleted }
        return Array((active + completed).prefix(2))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            FFSectionHeader("储蓄目标", subtitle: summary.subtitle(masked: hideAmounts)) {
                Button("管理") {
                    FinFlowHaptics.selection()
                    onManage()
                }
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.brandInk)
                .accessibilityIdentifier("home.goals.manage")
            }

            if featuredGoals.isEmpty {
                Button {
                    FinFlowHaptics.selection()
                    onManage()
                } label: {
                    HStack(spacing: FinFlowLayout.groupSpacing) {
                        Image(systemName: "target")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(FinFlowColor.textSecondary)
                            .frame(width: 22)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("还没有储蓄目标")
                                .font(FinFlowFont.label)
                                .foregroundStyle(FinFlowColor.ink)
                            Text("设定一个金额，开始积累")
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textSecondary)
                        }

                        Spacer(minLength: FinFlowLayout.tightSpacing)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(FinFlowColor.textTertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.goals.empty")
            } else {
                ForEach(featuredGoals) { goal in
                    goalRow(goal)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func goalRow(_ goal: SavingsGoal) -> some View {
        let goalSnapshot = snapshot(for: goal)
        let detail = detailLabel(for: goal, snapshot: goalSnapshot)

        return Button {
            FinFlowHaptics.selection()
            onManage()
        } label: {
            VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                HStack(spacing: FinFlowLayout.groupSpacing) {
                    Image(systemName: goal.icon)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(width: 22)

                    Text(goal.name)
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                        .lineLimit(1)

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
                    Text("已存 \(FinFlowFormat.money(goalSnapshot.saved, masked: hideAmounts)) / \(FinFlowFormat.money(goalSnapshot.target, masked: hideAmounts))")
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: FinFlowLayout.tightSpacing)

                    Text(detail)
                        .font(FinFlowFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.goal.row")
    }

    private func snapshot(for goal: SavingsGoal) -> SavingsGoalSnapshot {
        FinanceCalculator.savingsGoalSnapshot(
            target: goal.targetAmount,
            saved: goal.savedAmount,
            targetDate: goal.targetDate,
            now: now
        )
    }

    private func detailLabel(for goal: SavingsGoal, snapshot: SavingsGoalSnapshot) -> String {
        if snapshot.isCompleted {
            return "完成"
        }
        if let monthly = snapshot.monthlyNeeded,
           let targetDate = goal.targetDate,
           Calendar.current.startOfDay(for: targetDate) >= Calendar.current.startOfDay(for: now) {
            return "每月约 \(FinFlowFormat.money(monthly, masked: hideAmounts))"
        }
        return "还差 \(FinFlowFormat.money(snapshot.remaining, masked: hideAmounts))"
    }
}

private extension SavingsGoalSummary {
    func subtitle(masked: Bool) -> String {
        guard count > 0 else { return "为目标设定金额和时间" }
        if completedCount == count {
            return "\(count) 个目标 · 已全部达成"
        }
        return "已完成 \(completedCount) / \(count) · 已存 \(FinFlowFormat.money(totalSaved, masked: masked))"
    }
}
