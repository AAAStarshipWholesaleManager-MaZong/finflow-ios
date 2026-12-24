import SwiftData
import SwiftUI

struct ExportDataView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query(sort: \SavingsGoal.createdAt, order: .reverse) private var goals: [SavingsGoal]
    @Query(sort: \Budget.createdAt) private var budgets: [Budget]

    @State private var fileURL: URL?
    @State private var errorMessage: String?
    @State private var isExporting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                FinFlowSheetHeader(
                    title: "Export Data",
                    subtitle: "导出一份本机账本备份，便于你自己保存或迁移。",
                    closeAccessibilityLabel: "关闭数据导出",
                    onClose: { dismiss() }
                )

                VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                    exportMetric(title: "账户", value: "\(accounts.count)")
                    exportMetric(title: "账单", value: "\(transactions.count)")
                    exportMetric(title: "转账", value: "\(transfers.count)")
                    exportMetric(title: "分类", value: "\(categories.count)")
                    exportMetric(title: "预算", value: "\(budgets.count)")
                    exportMetric(title: "储蓄目标", value: "\(goals.count)")
                }
                .padding(FinFlowLayout.groupSpacing)
                .ffInputCard()

                if let fileURL {
                    VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                        Label("导出文件已生成", systemImage: "checkmark.circle.fill")
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.ink)
                        Text(fileURL.lastPathComponent)
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                            .lineLimit(2)
                        ShareLink(item: fileURL) {
                            Label("分享导出文件", systemImage: "square.and.arrow.up")
                                .font(FinFlowFont.strong)
                                .foregroundStyle(FinFlowColor.onBrand)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .tint(FinFlowColor.brand)
                        .accessibilityIdentifier("export.share")
                    }
                    .padding(FinFlowLayout.groupSpacing)
                    .ffInputCard()
                }

                Button {
                    export()
                } label: {
                    HStack(spacing: FinFlowLayout.tightSpacing) {
                        if isExporting {
                            ProgressView()
                                .tint(FinFlowColor.onBrand)
                        } else {
                            Image(systemName: "doc.badge.arrow.up")
                        }
                        Text(isExporting ? "正在生成…" : "生成导出文件")
                    }
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.onBrand)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(FinFlowColor.brand)
                .disabled(isExporting)
                .accessibilityIdentifier("export.generate")

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.expense)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text("导出为 JSON 备份，包含账户、账单、转账、分类、预算和储蓄目标。账户尾号与备注会原样包含在文件中，请妥善保管。当前版本仅支持导出，导入/恢复功能尚未启用。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .padding(.top, FinFlowSpacing.xs)
            .padding(.bottom, FinFlowSpacing.xl)
        }
        .background(FinFlowColor.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.background)
    }

    private func exportMetric(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.textSecondary)
            Spacer()
            Text(value)
                .font(FinFlowFont.label)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.ink)
        }
        .accessibilityElement(children: .combine)
    }

    private func export() {
        guard !isExporting else { return }
        isExporting = true
        errorMessage = nil
        do {
            fileURL = try LedgerExportService.writeTemporaryFile(context: modelContext)
            isExporting = false
            FinFlowHaptics.success()
        } catch {
            isExporting = false
            errorMessage = "生成导出文件失败，请稍后重试。"
        }
    }
}
