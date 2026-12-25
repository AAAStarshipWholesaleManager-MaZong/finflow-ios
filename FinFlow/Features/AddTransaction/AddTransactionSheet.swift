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

    /// When non-nil the sheet edits the existing record in place instead of
    /// creating a new one. The entry type is fixed while editing.
    let editingEntry: LedgerEntry?
    /// Optional draft from the receipt scanner (Back Tap shortcut). It only
    /// prefills the form; saving still requires an explicit confirmation.
    let prefilledReceipt: ReceiptDraft?
    let onSaved: (() -> Void)?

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
    @State private var appliedReceiptCategory = false

    @FocusState private var focusedField: Field?
    @Namespace private var categorySelectionNamespace

    private enum Field: Hashable {
        case amount
        case note
        case tag
    }

    init(
        initialKind: TransactionKind,
        editingEntry: LedgerEntry? = nil,
        prefilledReceipt: ReceiptDraft? = nil,
        onSaved: (() -> Void)? = nil
    ) {
        self.editingEntry = editingEntry
        self.prefilledReceipt = prefilledReceipt
        self.onSaved = onSaved
        switch editingEntry {
        case .transaction(let transaction)?:
            _kind = State(initialValue: transaction.kind)
            _amountText = State(initialValue: Self.editableAmountText(transaction.amount))
            _selectedCategoryID = State(initialValue: transaction.category?.id)
            _selectedAccountID = State(initialValue: transaction.account?.id)
            _date = State(initialValue: transaction.date)
            _note = State(initialValue: transaction.note)
            _tags = State(initialValue: transaction.tags)
            _attachmentData = State(initialValue: transaction.attachmentData)
        case .transfer(let transfer)?:
            _kind = State(initialValue: .transfer)
            _amountText = State(initialValue: Self.editableAmountText(transfer.amount))
            _fromAccountID = State(initialValue: transfer.fromAccount?.id)
            _toAccountID = State(initialValue: transfer.toAccount?.id)
            _date = State(initialValue: transfer.date)
            _note = State(initialValue: transfer.note)
        case nil:
            if let receipt = prefilledReceipt {
                _kind = State(initialValue: receipt.kind)
                _amountText = State(initialValue: Self.editableAmountText(receipt.amount))
                _note = State(initialValue: receipt.note)
                _date = State(initialValue: receipt.date)
            } else {
                _kind = State(initialValue: initialKind)
            }
        }
    }

    private var isEditing: Bool {
        editingEntry != nil
    }

    private var editingTransaction: Transaction? {
        if case .transaction(let transaction)? = editingEntry { return transaction }
        return nil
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                header
                if !isEditing {
                    EntryTypePicker(kind: $kind, onSelect: selectKind)
                }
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
            .padding(.top, FinFlowSpacing.lg)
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
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.background)
        .onAppear {
            configureDefaults(forceCategory: !isEditing)
        }
        .task {
            // Focus the amount as soon as a new entry sheet opens so the number
            // pad is ready without an extra tap. Editing an existing record is
            // left quiet so the keyboard does not cover its fields.
            guard !isEditing else { return }
            try? await Task.sleep(nanoseconds: 420_000_000)
            if focusedField == nil {
                focusedField = .amount
            }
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
            guard !isEditing, prefilledReceipt == nil else { return }
            if let amount = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_AMOUNT"] {
                amountText = FinFlowFormat.sanitizeAmountInput(amount)
            }
            #endif
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: FinFlowLayout.groupSpacing) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isEditing ? "编辑账单" : "记一笔")
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
                Text(isEditing ? "修改后会同步更新余额与统计" : "几秒钟，记下这一笔")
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
        VStack(spacing: FinFlowLayout.tightSpacing) {
            Text(kind == .transfer ? "转账金额" : "金额")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)

            HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.microSpacing) {
                Text("¥")
                    .font(.system(size: 26, weight: .regular))
                    .foregroundStyle(FinFlowColor.textSecondary)

                TextField("0.00", text: $amountText)
                    .font(.system(size: 44, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(FinFlowColor.ink)
                    .keyboardType(.decimalPad)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 240)
                    .focused($focusedField, equals: .amount)
                    .accessibilityLabel("金额")
                    .accessibilityIdentifier("amountField")

                // Mirrors the leading currency symbol invisibly so the amount
                // digits and the underline share the exact same centre line.
                Text("¥")
                    .font(.system(size: 26, weight: .regular))
                    .hidden()
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, FinFlowLayout.microSpacing)
            .contentShape(Rectangle())
            .onTapGesture {
                focusedField = .amount
            }

            Rectangle()
                .fill(focusedField == .amount ? FinFlowColor.brand : FinFlowColor.hairline)
                .frame(width: 96, height: 1)
                .animation(FinFlowMotion.quick, value: focusedField)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, FinFlowLayout.tightSpacing)
    }

    // MARK: Category

    private var categoryBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("分类")

            if filteredCategories.isEmpty {
                Text("还没有可用的分类，请先在分类管理中创建。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .padding(FinFlowLayout.groupSpacing)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ffInputCard()
            } else {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: FinFlowLayout.microSpacing), count: 4),
                    spacing: FinFlowLayout.microSpacing
                ) {
                    ForEach(filteredCategories) { category in
                        CategoryTile(
                            category: category,
                            isSelected: selectedCategoryID == category.id,
                            selectionNamespace: categorySelectionNamespace
                        ) {
                            selectCategory(category)
                        }
                    }
                }
            }
        }
    }

    // MARK: Account

    private var accountBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(kind == .transfer ? "转出与转入账户" : "账户")

            if kind == .transfer {
                VStack(spacing: FinFlowLayout.tightSpacing) {
                    AccountMenuRow(
                        caption: "转出账户",
                        account: fromAccount,
                        accounts: accounts,
                        selection: $fromAccountID
                    )

                    AccountMenuRow(
                        caption: "转入账户",
                        account: toAccount,
                        accounts: accounts,
                        selection: $toAccountID
                    )
                }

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
            }
        }
    }

    // MARK: Date & time

    private var timingBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("日期与时间")

            HStack(spacing: FinFlowLayout.tightSpacing) {
                Image(systemName: "calendar")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FinFlowColor.textTertiary)

                DatePicker("日期", selection: $date, displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.compact)

                Spacer(minLength: FinFlowLayout.tightSpacing)

                DatePicker("时间", selection: $date, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.compact)
            }
            .padding(.horizontal, FinFlowLayout.tightSpacing)
        }
    }

    // MARK: Note

    private var noteBlock: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            sectionTitle("备注")

            HStack(alignment: .top, spacing: FinFlowLayout.tightSpacing) {
                TextField("写点什么，方便以后想起来", text: $note, axis: .vertical)
                    .font(FinFlowFont.body)
                    .foregroundStyle(FinFlowColor.ink)
                    .lineLimit(1...3)
                    .focused($focusedField, equals: .note)
                    .submitLabel(.done)
            }
            .padding(FinFlowLayout.groupSpacing)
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
            .padding(FinFlowLayout.groupSpacing)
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
            .padding(FinFlowLayout.groupSpacing)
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

    private var saveButton: some View {
        Button(action: save) {
            saveLabel
                .foregroundStyle(canSave ? FinFlowColor.onBrand : FinFlowColor.textTertiary)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        .fill(canSave ? FinFlowColor.brand : FinFlowColor.surfaceMuted)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        .strokeBorder(canSave ? Color.clear : FinFlowColor.hairline, lineWidth: 0.7)
                )
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.985, pressedOpacity: 0.9))
        .disabled(!canSave)
        .animation(reduceMotion ? nil : FinFlowMotion.value, value: canSave)
        .accessibilityLabel(saveTitle)
        .accessibilityIdentifier("saveButton")
    }

    private var saveLabel: some View {
        HStack(spacing: 8) {
            Image(systemName: isSaving ? "hourglass" : "checkmark")
                .font(.system(size: 14, weight: .semibold))
            Text(saveTitle)
                .font(.system(size: 16, weight: .semibold))
        }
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
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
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
            guard selectedCategory != nil else { return false }
            if accounts.isEmpty { return true }
            if selectedAccount != nil { return true }
            // Preserve an existing account-less record when accounts were added later.
            return editingTransaction != nil && editingTransaction?.account == nil
        }
    }

    private var saveTitle: String {
        if isEditing { return "保存修改" }
        return switch kind {
        case .transfer: "保存转账"
        case .expense: "保存支出"
        case .income: "保存收入"
        }
    }

    // MARK: Actions

    private func configureDefaults(forceCategory: Bool) {
        if !isEditing {
            if selectedAccountID == nil {
                selectedAccountID = accounts.first?.id
            }
            if fromAccountID == nil {
                fromAccountID = accounts.first?.id
            }
            if toAccountID == nil {
                toAccountID = accounts.dropFirst().first?.id ?? accounts.first?.id
            }
        }

        guard kind != .transfer else { return }

        let pool = categories
            .filter { $0.kind == kind }
            .sorted { $0.sortOrder < $1.sortOrder }
        let currentIsValid = pool.contains { $0.id == selectedCategoryID }

        if !appliedReceiptCategory,
           let receipt = prefilledReceipt,
           let match = pool.first(where: { $0.name == receipt.suggestedCategoryName }) {
            selectedCategoryID = match.id
            appliedReceiptCategory = true
            return
        }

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
        withAnimation(reduceMotion ? nil : FinFlowMotion.elasticSpring) {
            selectedCategoryID = category.id
        }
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

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        if let editingEntry {
            switch editingEntry {
            case .transaction(let transaction):
                guard let selectedCategory else { return }
                transaction.amount = amount
                transaction.date = date
                transaction.note = trimmedNote
                transaction.tags = tags
                transaction.attachmentData = attachmentData
                transaction.account = selectedAccount
                transaction.category = selectedCategory

            case .transfer(let transfer):
                guard let fromAccount, let toAccount, fromAccount.id != toAccount.id else { return }
                transfer.amount = amount
                transfer.date = date
                transfer.note = trimmedNote
                transfer.fromAccount = fromAccount
                transfer.toAccount = toAccount
            }
        } else {
            switch kind {
            case .transfer:
                guard let fromAccount, let toAccount, fromAccount.id != toAccount.id else { return }
                let transfer = Transfer(
                    amount: amount,
                    date: date,
                    note: trimmedNote,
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
                    note: trimmedNote,
                    tags: tags,
                    attachmentData: attachmentData,
                    account: selectedAccount,
                    category: selectedCategory
                )
                modelContext.insert(transaction)
            }
        }

        do {
            try modelContext.save()
            FinFlowHaptics.success()
            dismiss()
            onSaved?()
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
