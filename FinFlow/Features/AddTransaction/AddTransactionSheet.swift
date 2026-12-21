import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct AddTransactionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    @State private var kind: TransactionKind
    @State private var amountText = ""
    @State private var selectedCategoryID: UUID?
    @State private var selectedAccountID: UUID?
    @State private var fromAccountID: UUID?
    @State private var toAccountID: UUID?
    @State private var date = Date()
    @State private var note = ""
    @State private var tags: [String] = []
    @State private var tagDraft = ""
    @State private var attachmentData: Data?
    @State private var photoItem: PhotosPickerItem?
    @State private var errorMessage: String?
    @State private var isSaving = false
    @State private var didApplyDebugPrefill = false

    @FocusState private var focusedField: Field?
    @Namespace private var typeNamespace

    private enum Field: Hashable {
        case amount
        case note
        case tag
    }

    init(initialKind: TransactionKind) {
        _kind = State(initialValue: initialKind)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                header
                EntryTypePicker(kind: $kind, namespace: typeNamespace, onSelect: selectKind)
                amountBlock
                if kind != .transfer {
                    categoryBlock
                }
                if kind == .transfer || !accounts.isEmpty {
                    accountBlock
                } else {
                    accountlessBlock
                }
                timingBlock
                noteBlock
                tagBlock
                attachmentBlock
                if let errorMessage {
                    inlineError(errorMessage)
                }
            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .padding(.top, FinFlowSpacing.xs)
            .padding(.bottom, FinFlowLayout.moduleSpacing)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(FinFlowColor.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            saveBar
        }
        .environment(\.finFlowHideAmounts, false)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .presentationBackground(FinFlowColor.background)
        .onAppear {
            configureDefaults(forceCategory: true)
        }
        .onChange(of: kind) { _, _ in
            configureDefaults(forceCategory: true)
        }
        .onChange(of: accounts.count) { _, _ in
            configureDefaults(forceCategory: false)
        }
        .onChange(of: categories.count) { _, _ in
            configureDefaults(forceCategory: false)
        }
        .onChange(of: amountText) { _, newValue in
            let sanitised = FinFlowFormat.sanitizeAmountInput(newValue)
            if sanitised != newValue {
                amountText = sanitised
            }
        }
        .onChange(of: note) { _, newValue in
            if newValue.count > 80 {
                note = String(newValue.prefix(80))
            }
        }
        .onChange(of: photoItem) { _, newItem in
            loadAttachment(newItem)
        }
        .task {
            // Debug-only prefill for the CI simulator screenshot pass. No effect in Release.
            #if DEBUG
            guard !didApplyDebugPrefill else { return }
            didApplyDebugPrefill = true
            if let amount = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_AMOUNT"] {
                amountText = FinFlowFormat.sanitizeAmountInput(amount)
            }
            #endif
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: FinFlowLayout.groupSpacing) {
            VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                Text("记一笔")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                Text("几秒钟，记下这一笔。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            Spacer()

            GlassCircleIconButton(systemName: "xmark", accessibilityLabel: "关闭记账面板") {
                dismiss()
            }
        }
    }

    // MARK: Amount

    private var amountBlock: some View {
        VStack(spacing: 11) {
            Text(kind == .transfer ? "转账金额" : "金额")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(FinFlowColor.textTertiary)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("¥")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(FinFlowColor.textSecondary)

                TextField("0.00", text: $amountText)
                    .font(.system(size: 46, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(FinFlowColor.ink)
                    .keyboardType(.decimalPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 220)
                    .focused($focusedField, equals: .amount)
                    .accessibilityLabel("金额")
                    .accessibilityIdentifier("amountField")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .onTapGesture {
                focusedField = .amount
            }

            Capsule()
                .fill(focusedField == .amount ? FinFlowColor.brand : FinFlowColor.hairline)
                .frame(width: 128, height: 2)
                .animation(.easeOut(duration: 0.18), value: focusedField)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    // MARK: Category

    private var categoryBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("分类")

            if filteredCategories.isEmpty {
                Text("还没有可用的分类，请先在分类管理中创建。")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ffInputCard()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(filteredCategories) { category in
                            CategoryTile(
                                category: category,
                                isSelected: selectedCategoryID == category.id
                            ) {
                                selectCategory(category)
                            }
                        }
                    }
                    .padding(.vertical, 3)
                    .padding(.horizontal, 1)
                }
            }
        }
    }

    // MARK: Account

    private var accountBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(kind == .transfer ? "转出与转入账户" : "账户")

            if kind == .transfer {
                VStack(spacing: 0) {
                    AccountMenuRow(
                        caption: "转出账户",
                        account: fromAccount,
                        accounts: accounts,
                        selection: $fromAccountID
                    )

                    Rectangle()
                        .fill(FinFlowColor.hairline)
                        .frame(height: 0.8)
                        .padding(.leading, 64)

                    AccountMenuRow(
                        caption: "转入账户",
                        account: toAccount,
                        accounts: accounts,
                        selection: $toAccountID
                    )
                }
                .ffInputCard()

                if hasSameTransferAccounts {
                    Label("转出和转入账户不能相同", systemImage: "exclamationmark.circle.fill")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(FinFlowColor.expense)
                        .padding(.leading, 2)
                }
            } else {
                AccountMenuRow(
                    caption: kind == .income ? "收入账户" : "支出账户",
                    account: selectedAccount,
                    accounts: accounts,
                    selection: $selectedAccountID
                )
                .ffInputCard()
            }
        }
    }

    // MARK: Date & time

    private var timingBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("日期与时间")

            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 7) {
                    Label("日期", systemImage: "calendar")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(FinFlowColor.textSecondary)
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle()
                    .fill(FinFlowColor.hairline)
                    .frame(width: 0.8, height: 44)
                    .padding(.horizontal, 12)

                VStack(alignment: .leading, spacing: 7) {
                    Label("时间", systemImage: "clock")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(FinFlowColor.textSecondary)
                    DatePicker("时间", selection: $date, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .ffInputCard()
        }
    }

    // MARK: Note

    private var noteBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("备注")

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FinFlowColor.textTertiary)
                    .padding(.top, 2)

                TextField("写点什么，方便以后想起来", text: $note, axis: .vertical)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(FinFlowColor.ink)
                    .lineLimit(1...3)
                    .focused($focusedField, equals: .note)
                    .submitLabel(.done)
            }
            .padding(14)
            .ffInputCard()
        }
    }

    // MARK: Tags

    private var tagBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("标签")

            VStack(alignment: .leading, spacing: 10) {
                if !tags.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(tags, id: \.self) { tag in
                                TagChip(text: tag) {
                                    removeTag(tag)
                                }
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    TextField("添加标签，如：午餐", text: $tagDraft)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(FinFlowColor.ink)
                        .focused($focusedField, equals: .tag)
                        .submitLabel(.done)
                        .onSubmit(addTag)

                    Button(action: addTag) {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(
                                canAddTag ? FinFlowColor.brandInk : FinFlowColor.textTertiary
                            )
                            .frame(width: 32, height: 32)
                            .background(
                                Circle().fill(
                                    canAddTag
                                        ? FinFlowColor.brand.opacity(0.12)
                                        : FinFlowColor.surfaceMuted
                                )
                            )
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.92))
                    .disabled(!canAddTag)
                    .accessibilityLabel("添加标签")
                }
            }
            .padding(14)
            .ffInputCard()
        }
    }

    // MARK: Attachment

    private var attachmentBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("附件")

            HStack(spacing: 12) {
                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    ZStack {
                        RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                            .fill(FinFlowColor.surfaceMuted)
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(FinFlowColor.textSecondary)
                    }
                    .frame(width: 56, height: 56)
                }
                .accessibilityLabel("添加图片附件")

                if let attachmentData, let image = UIImage(data: attachmentData) {
                    ZStack(alignment: .topTrailing) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous))

                        Button {
                            self.attachmentData = nil
                            self.photoItem = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(Color.white, Color.black.opacity(0.55))
                        }
                        .buttonStyle(.plain)
                        .offset(x: 6, y: -6)
                        .accessibilityLabel("移除附件")
                    }
                } else {
                    Text("最多添加 1 张图片\n仅保存在本机")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(FinFlowColor.textTertiary)
                        .lineSpacing(2)
                }

                Spacer(minLength: 0)
            }
            .padding(14)
            .ffInputCard()
        }
    }

    // MARK: Save bar

    private var saveBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(FinFlowColor.hairline.opacity(0.85))
                .frame(height: 0.8)

            saveButton
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.groupSpacing)
                .padding(.bottom, FinFlowLayout.navigationBottomGap)
        }
        .background(FinFlowColor.background)
    }

    @ViewBuilder
    private var saveButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: save) {
                saveLabel
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.roundedRectangle(radius: FinFlowRadius.control))
            .controlSize(.large)
            .tint(FinFlowColor.brand)
            .disabled(!canSave)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(saveTitle)
            .accessibilityIdentifier("saveButton")
        } else {
            Button(action: save) {
                saveLabel
            }
            .buttonStyle(FFPrimaryButtonStyle(tint: FinFlowColor.brand))
            .disabled(!canSave)
            .frame(maxWidth: .infinity)
            .opacity(canSave ? 1 : 0.62)
            .accessibilityLabel(saveTitle)
            .accessibilityIdentifier("saveButton")
        }
    }

    private var saveLabel: some View {
        HStack(spacing: 8) {
            Image(systemName: isSaving ? "hourglass" : "checkmark")
                .font(.system(size: 14, weight: .bold))
            Text(saveTitle)
                .font(.system(size: 16, weight: .semibold))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 50)
    }

    private func inlineError(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.circle.fill")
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

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(FinFlowFont.caption)
            .foregroundStyle(FinFlowColor.textSecondary)
            .padding(.leading, 2)
    }

    /// Bookkeeping without personal assets: expenses/income still save with
    /// `Transaction.account == nil`; no account picker is required.
    private var accountlessBlock: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            sectionTitle("记账方式")
            HStack(spacing: FinFlowLayout.groupSpacing) {
                Image(systemName: "wallet.pass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(FinFlowColor.brandInk)
                    .frame(width: 38, height: 38)
                    .background(
                        RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                            .fill(FinFlowColor.brand.opacity(0.10))
                    )

                VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                    Text("日常记账")
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    Text("未配置个人资产，本次仅记录收支。")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(FinFlowLayout.groupSpacing)
            .frame(maxWidth: .infinity, alignment: .leading)
            .ffInputCard()
        }
    }

    // MARK: Derived state

    private var filteredCategories: [Category] {
        categories
            .filter { $0.kind == kind }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private var selectedAccount: Account? {
        accounts.first { $0.id == selectedAccountID }
    }

    private var fromAccount: Account? {
        accounts.first { $0.id == fromAccountID }
    }

    private var toAccount: Account? {
        accounts.first { $0.id == toAccountID }
    }

    private var selectedCategory: Category? {
        categories.first { $0.id == selectedCategoryID }
    }

    private var amountDecimal: Decimal? {
        guard let value = FinFlowFormat.parseAmount(amountText), value > 0 else { return nil }
        return value
    }

    private var hasSameTransferAccounts: Bool {
        guard let fromAccount, let toAccount else { return false }
        return fromAccount.id == toAccount.id
    }

    private var tagDraftTrimmed: String {
        tagDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canAddTag: Bool {
        !tagDraftTrimmed.isEmpty && tags.count < 5
    }

    private var canSave: Bool {
        guard !isSaving, amountDecimal != nil else { return false }

        switch kind {
        case .transfer:
            guard let fromAccount, let toAccount else { return false }
            return fromAccount.id != toAccount.id
        case .expense, .income:
            if accounts.isEmpty { return selectedCategory != nil }
            return selectedAccount != nil && selectedCategory != nil
        }
    }

    private var saveTitle: String {
        switch kind {
        case .transfer: "保存转账"
        case .expense: "保存支出"
        case .income: "保存收入"
        }
    }

    // MARK: Actions

    private func configureDefaults(forceCategory: Bool) {
        if selectedAccountID == nil {
            selectedAccountID = accounts.first?.id
        }
        if fromAccountID == nil {
            fromAccountID = accounts.first?.id
        }
        if toAccountID == nil {
            toAccountID = accounts.dropFirst().first?.id ?? accounts.first?.id
        }

        guard kind != .transfer else { return }

        let pool = categories
            .filter { $0.kind == kind }
            .sorted { $0.sortOrder < $1.sortOrder }
        let currentIsValid = pool.contains { $0.id == selectedCategoryID }

        if forceCategory || !currentIsValid {
            selectedCategoryID = (pool.first(where: { $0.isDefault }) ?? pool.first)?.id
        }
    }

    private func selectKind(_ newKind: TransactionKind) {
        guard newKind != kind else { return }
        FinFlowHaptics.selection()
        withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
            kind = newKind
        }
    }

    private func selectCategory(_ category: Category) {
        guard selectedCategoryID != category.id else { return }
        FinFlowHaptics.selection()
        selectedCategoryID = category.id
    }

    private func addTag() {
        let candidate = tagDraftTrimmed
        guard !candidate.isEmpty, tags.count < 5 else { return }
        guard !tags.contains(candidate) else {
            tagDraft = ""
            return
        }
        tags.append(candidate)
        tagDraft = ""
        FinFlowHaptics.selection()
    }

    private func removeTag(_ tag: String) {
        tags.removeAll { $0 == tag }
        FinFlowHaptics.selection()
    }

    private func loadAttachment(_ item: PhotosPickerItem?) {
        guard let item else { return }

        Task { @MainActor in
            guard let data = try? await item.loadTransferable(type: Data.self) else {
                errorMessage = "图片读取失败，请重试。"
                return
            }

            if let image = UIImage(data: data),
               let jpeg = image.jpegData(compressionQuality: 0.72) {
                attachmentData = jpeg
            } else {
                attachmentData = data
            }
        }
    }

    private func save() {
        guard canSave, let amount = amountDecimal else { return }

        focusedField = nil
        isSaving = true
        defer { isSaving = false }

        switch kind {
        case .transfer:
            guard let fromAccount, let toAccount, fromAccount.id != toAccount.id else { return }
            let transfer = Transfer(
                amount: amount,
                date: date,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                fromAccount: fromAccount,
                toAccount: toAccount
            )
            modelContext.insert(transfer)

        case .expense, .income:
            guard let selectedCategory else { return }
            let transaction = Transaction(
                amount: amount,
                kind: kind,
                date: date,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                tags: tags,
                attachmentData: attachmentData,
                account: selectedAccount,
                category: selectedCategory
            )
            modelContext.insert(transaction)
        }

        do {
            try modelContext.save()
            FinFlowHaptics.success()
            dismiss()
        } catch {
            modelContext.rollback()
            errorMessage = "保存失败，请稍后重试。"
        }
    }
}

private struct TagChip: View {
    let text: String
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 3) {
            Text("#\(text)")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(FinFlowColor.brandInk)

            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(FinFlowColor.brandInk)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("移除标签 \(text)")
        }
        .padding(.leading, 10)
        .padding(.trailing, 2)
        .padding(.vertical, 2)
        .background(Capsule(style: .continuous).fill(FinFlowColor.brand.opacity(0.10)))
    }
}
