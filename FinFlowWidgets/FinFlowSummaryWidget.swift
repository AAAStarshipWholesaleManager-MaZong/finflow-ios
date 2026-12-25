import SwiftUI
import UIKit
import WidgetKit

struct FinFlowWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: FinFlowWidgetSnapshot?
    let isPlaceholder: Bool
}

struct FinFlowProvider: TimelineProvider {
    func placeholder(in context: Context) -> FinFlowWidgetEntry {
        FinFlowWidgetEntry(date: .now, snapshot: .placeholder, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (FinFlowWidgetEntry) -> Void) {
        let loaded = FinFlowWidgetStore.load()
        completion(
            FinFlowWidgetEntry(
                date: .now,
                snapshot: context.isPreview ? (loaded ?? .placeholder) : loaded,
                isPlaceholder: loaded == nil
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FinFlowWidgetEntry>) -> Void) {
        let entry = FinFlowWidgetEntry(
            date: .now,
            snapshot: FinFlowWidgetStore.load(),
            isPlaceholder: false
        )
        let refresh = Calendar.current.date(byAdding: .minute, value: 30, to: .now) ?? Date().addingTimeInterval(1_800)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

struct FinFlowSummaryWidget: Widget {
    private let kind = "FinFlowSummaryWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FinFlowProvider()) { entry in
            FinFlowWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("FinFlow 本月概览")
        .description("查看总资产、本月收支和预算进度，轻点打开 FinFlow。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct FinFlowWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FinFlowWidgetEntry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                switch family {
                case .systemMedium:
                    mediumView(snapshot)
                default:
                    smallView(snapshot)
                }
            } else {
                emptyView
            }
        }
        .containerBackground(for: .widget) {
            Color(uiColor: .systemBackground)
        }
        .widgetURL(URL(string: "finflow://statistics"))
    }

    // MARK: Small

    private func smallView(_ snapshot: FinFlowWidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(snapshot.hasAccounts ? "总资产" : "本月花销")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text("\(monthNumber)月")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(.tertiary)
            }

            Text(money(snapshot.hasAccounts ? snapshot.totalBalance : snapshot.monthExpense, code: snapshot.currencyCode))
                .font(.system(size: 22, weight: .semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.62)
                .lineLimit(1)
                .padding(.top, 4)

            Text("本月净结余 \(money(snapshot.monthNet, code: snapshot.currencyCode))")
                .font(.system(size: 11, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, 2)

            Spacer(minLength: 4)

            if let limit = snapshot.overallBudgetLimit, let spent = snapshot.overallBudgetSpent {
                let ratio = ratio(spent, limit)
                ProgressView(value: min(max(ratio, 0), 1))
                    .tint(ratio > 1 ? .ffExpense : .ffBrand)
                Text(ratio > 1 ? "预算已超支" : "预算已用 \(percent(ratio))")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            } else if snapshot.hasAccounts {
                Text("\(snapshot.accountCount) 个账户")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Medium

    private func mediumView(_ snapshot: FinFlowWidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("FinFlow")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(monthNumber)月 · \(snapshot.hasAccounts ? "\(snapshot.accountCount) 个账户" : "日常记账")")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(.tertiary)
            }

            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(snapshot.hasAccounts ? "总资产" : "本月花销")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(money(snapshot.hasAccounts ? snapshot.totalBalance : snapshot.monthExpense, code: snapshot.currencyCode))
                        .font(.system(size: 25, weight: .semibold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.64)
                        .lineLimit(1)
                    Text("本月净结余 \(money(snapshot.monthNet, code: snapshot.currencyCode))")
                        .font(.system(size: 11, weight: .regular))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()

                VStack(alignment: .leading, spacing: 4) {
                    metricRow("收入", amount: snapshot.monthIncome, code: snapshot.currencyCode, tint: .ffIncome)
                    metricRow("支出", amount: snapshot.monthExpense, code: snapshot.currencyCode, tint: .ffExpense)

                    if let limit = snapshot.overallBudgetLimit, let spent = snapshot.overallBudgetSpent {
                        let ratio = ratio(spent, limit)
                        ProgressView(value: min(max(ratio, 0), 1))
                            .tint(ratio > 1 ? .ffExpense : .ffBrand)
                            .padding(.top, 2)
                        Text(ratio > 1 ? "预算已超支" : "预算已用 \(percent(ratio))")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer(minLength: 0)

            HStack {
                Link(destination: URL(string: "finflow://scan")!) {
                    Label("识别小票记账", systemImage: "doc.text.viewfinder")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.ffBrand)
                }
                Spacer()
                Link(destination: URL(string: "finflow://add")!) {
                    Label("记一笔", systemImage: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.ffBrand)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func metricRow(_ title: String, amount: Decimal, code: String, tint: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Text(money(amount, code: code))
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
    }

    private var emptyView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("FinFlow")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text("打开 FinFlow")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.primary)
            Text("同步本月账本后，这里会显示总资产、收支与预算。")
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Formatting

    private var monthNumber: Int {
        Calendar.current.component(.month, from: entry.date)
    }

    private func ratio(_ spent: Decimal, _ limit: Decimal) -> Double {
        guard limit > 0 else { return 0 }
        return NSDecimalNumber(decimal: spent / limit).doubleValue
    }

    private func percent(_ ratio: Double) -> String {
        "\(Int((max(ratio, 0) * 100).rounded()))%"
    }

    private func money(_ amount: Decimal, code: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.currencyCode = code
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSDecimalNumber(decimal: amount)) ?? "¥0.00"
    }
}

private extension Color {
    static let ffBrand = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.478, green: 0.655, blue: 1.0, alpha: 1)
            : UIColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1)
    })

    static let ffIncome = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.353, green: 0.851, blue: 0.961, alpha: 1)
            : UIColor(red: 0.043, green: 0.490, blue: 0.722, alpha: 1)
    })

    static let ffExpense = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.85, green: 0.63, blue: 0.63, alpha: 1)
            : UIColor(red: 0.65, green: 0.33, blue: 0.33, alpha: 1)
    })
}
