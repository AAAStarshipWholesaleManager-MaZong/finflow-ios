import SwiftData
import SwiftUI
import UIKit

struct EntryDetailSheet: View {
    let entry: LedgerEntry

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var showDeleteConfirmation = false
    @State private var showEditor = false
    @State private var errorMessage: String?
    @State private var isDeleting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FinFlowSheetHeader(
                    title: "账单详情",
                    subtitle: nil,
                    closeAccessibilityLabel: "关闭账单详情",
                    onClose: { dismiss() }
                )

                hero

                detailsCard

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(FinFlowColor.expense)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            FinFlowColor.expense.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                }

                Button {
                    showEditor = true
                } label: {
                    Label("编辑这笔记录", systemImage: "pencil")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(FinFlowColor.brandInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            FinFlowColor.brand.opacity(0.10),
                            in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                .strokeBorder(FinFlowColor.brand.opacity(0.18), lineWidth: 0.8)
                        )
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.98))
                .disabled(isDeleting)
                .accessibilityIdentifier("entryDetail.edit")

                Button {
                    showDeleteConfirmation = true
                } label: {
                    Label("删除这笔记录", systemImage: "trash")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(FinFlowColor.expense)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            FinFlowColor.expense.opacity(0.09),
                            in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                .strokeBorder(FinFlowColor.expense.opacity(0.16), lineWidth: 0.8)
                        )
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.98))
                .disabled(isDeleting)
                .accessibilityHint("删除前会再次确认")

                Text("删除后，相关账户余额会自动恢复。")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(FinFlowColor.textTertiary)
                    .frame(maxWidth: .infinity)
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
        .sheet(isPresented: $showEditor) {
            AddTransactionSheet(initialKind: entry.kind, editingEntry: entry)
        }
        .confirmationDialog(
            "删除这笔记录？",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                deleteEntry()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后，相关账户余额会自动恢复。此操作无法撤销。")
        }
    }

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().fill(entry.tint.opacity(0.12))
                Image(systemName: entry.symbolName)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(entry.tint)
            }
            .frame(width: 62, height: 62)

            Text(displayTitle)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(FinFlowColor.ink)
                .multilineTextAlignment(.center)

            MoneyText(
                amount: entry.amount,
                sign: entry.amountSign,
                font: .system(size: 34, weight: .semibold),
                color: entry.amountTint
            )

            Text(entry.kind.title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(entry.amountTint)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(entry.amountTint.opacity(0.10)))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    // MARK: Details

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            detailRow(label: "类型", value: entry.kind.title)

            if case .transaction(let transaction) = entry {
                detailRow(label: "分类", value: transaction.category?.name ?? "未分类")
                detailRow(label: "账户", value: transaction.account?.name ?? "未关联账户")
            }

            if case .transfer(let transfer) = entry {
                detailRow(label: "转出账户", value: transfer.fromAccount?.name ?? "未关联账户")
                detailRow(label: "转入账户", value: transfer.toAccount?.name ?? "未关联账户")
            }

            detailRow(label: "日期", value: FinFlowFormat.longDate(entry.date))

            if !noteText.isEmpty {
                detailRow(label: "备注", value: noteText, alignment: .top)
            }

            if !tags.isEmpty {
                tagsRow
            }

            if let attachmentData, let image = UIImage(data: attachmentData) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("附件")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 168)
                        .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous))
                }
            }
        }
        .padding(16)
        .ffInputCard()
    }

    private func detailRow(
        label: String,
        value: String,
        alignment: VerticalAlignment = .firstTextBaseline
    ) -> some View {
        HStack(alignment: alignment, spacing: 12) {
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(FinFlowColor.textSecondary)
                .frame(width: 68, alignment: .leading)

            Text(value)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(FinFlowColor.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var tagsRow: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("标签")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(FinFlowColor.textSecondary)
                .frame(width: 68, alignment: .leading)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(tags, id: \.self) { tag in
                        Text("#\(tag)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(FinFlowColor.brandInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(FinFlowColor.brand.opacity(0.10)))
                    }
                }
            }
        }
    }

    // MARK: Entry values

    private var displayTitle: String {
        switch entry {
        case .transaction(let transaction):
            return transaction.category?.name ?? "未分类"
        case .transfer:
            return "账户转账"
        }
    }

    private var noteText: String {
        switch entry {
        case .transaction(let transaction):
            return transaction.note.trimmingCharacters(in: .whitespacesAndNewlines)
        case .transfer(let transfer):
            return transfer.note.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    private var tags: [String] {
        if case .transaction(let transaction) = entry {
            return transaction.tags
        }
        return []
    }

    private var attachmentData: Data? {
        if case .transaction(let transaction) = entry {
            return transaction.attachmentData
        }
        return nil
    }

    // MARK: Delete

    private func deleteEntry() {
        guard !isDeleting else { return }
        isDeleting = true

        switch entry {
        case .transaction(let transaction):
            modelContext.delete(transaction)
        case .transfer(let transfer):
            modelContext.delete(transfer)
        }

        do {
            try modelContext.save()
            FinFlowHaptics.success()
            dismiss()
        } catch {
            modelContext.rollback()
            errorMessage = "删除失败，请稍后重试。"
            isDeleting = false
        }
    }
}
