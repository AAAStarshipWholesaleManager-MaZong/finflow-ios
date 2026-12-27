import SwiftData
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Bill import preview

struct BillImportPreviewView: View {
    let preview: BillImportPreview

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var committedBatch: ImportBatch?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    summaryCard
                    totalsCard
                    if !preview.failures.isEmpty { failureCard }
                    if let errorMessage {
                        Text(LocalizedStringKey(errorMessage))
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }
                    if let committedBatch {
                        successCard(committedBatch)
                    } else {
                        Button {
                            commit()
                        } label: {
                            Text(preview.newRows.isEmpty ? "没有新交易可导入" : "确认导入 \(preview.newRows.count) 笔")
                                .font(FinFlowFont.strong)
                                .foregroundStyle(FinFlowColor.onBrand)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(
                                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                        .fill(FinFlowColor.brand)
                                )
                        }
                        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                        .disabled(preview.newRows.isEmpty)
                        .opacity(preview.newRows.isEmpty ? 0.45 : 1)
                        .accessibilityIdentifier("billImport.confirm")
                    }
                    Text("原始账单文件只在本机用于解析，不会保存或上传。")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.groupSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("导入预览")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .accessibilityIdentifier("billImport.cancel")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("billImport.done")
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(preview.source.title)
                .font(FinFlowFont.title)
                .foregroundStyle(FinFlowColor.ink)
            if let fileName = preview.fileName {
                LabeledContent("文件", value: fileName)
            }
            LabeledContent("导入账户", value: preview.accountName)
            LabeledContent("编码", value: preview.encodingName)
            LabeledContent("解析器版本", value: preview.parserVersion)
            if let earliest = preview.earliest, let latest = preview.latest {
                LabeledContent(
                    "时间范围",
                    value: "\(FinFlowFormat.longDate(earliest)) – \(FinFlowFormat.longDate(latest))"
                )
            }

            HStack(spacing: 10) {
                stat(title: "新增", value: preview.newRows.count, tint: FinFlowColor.brandInk)
                stat(title: "重复", value: preview.duplicateCount, tint: FinFlowColor.warning)
                stat(title: "失败", value: preview.failedCount, tint: FinFlowColor.expense)
            }
        }
        .font(FinFlowFont.caption)
        .padding(16)
        .ffInputCard()
    }

    private var totalsCard: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("收入合计")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Text(FinFlowFormat.money(preview.totalIncome))
                    .font(FinFlowFont.amountLarge)
                    .foregroundStyle(FinFlowColor.income)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .ffInputCard()

            VStack(alignment: .leading, spacing: 4) {
                Text("支出合计")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Text(FinFlowFormat.money(preview.totalExpense))
                    .font(FinFlowFont.amountLarge)
                    .foregroundStyle(FinFlowColor.expense)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .ffInputCard()
        }
    }

    private var failureCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("未导入的行")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
            ForEach(preview.failures.prefix(8)) { failure in
                Text("第 \(failure.lineNumber) 行 · \(failure.reason)")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }
            if preview.failures.count > 8 {
                Text("另有 \(preview.failures.count - 8) 行未显示")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ffInputCard()
    }

    private func successCard(_ batch: ImportBatch) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("导入完成", systemImage: "checkmark.circle.fill")
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.brandInk)
            Text("新增 \(batch.newCount) 笔 · 重复 \(batch.duplicateCount) 笔 · 失败 \(batch.failedCount) 笔")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.ink)
            Text("批次 \(batch.id.uuidString.prefix(8)) · 原始文件已丢弃")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ffInputCard()
    }

    private func stat(title: String, value: Int, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            Text("\(value)")
                .font(.system(size: 24, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(FinFlowColor.surfaceMuted)
        )
    }

    private func commit() {
        errorMessage = nil
        do {
            committedBatch = try FinFlowAutoRecordEngine.commitBill(preview, in: modelContext)
            FinFlowHaptics.success()
        } catch {
            errorMessage = "导入失败，请稍后重试"
        }
    }
}

// MARK: - Pending queue

struct PendingItemsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PendingItem.createdAt, order: .reverse) private var items: [PendingItem]
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    @State private var errorMessage: String?

    private var pending: [PendingItem] { items.filter { $0.status == .pending } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if pending.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "checkmark.circle")
                                .font(.system(size: 34, weight: .light))
                                .foregroundStyle(FinFlowColor.textTertiary)
                            Text("没有待确认交易")
                                .font(FinFlowFont.strong)
                                .foregroundStyle(FinFlowColor.ink)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 120)
                    } else {
                        if pending.contains(where: { ($0.parsedAmount ?? 0) > 0 }), !accounts.isEmpty {
                            Menu {
                                ForEach(accounts) { account in
                                    Button(account.name) {
                                        batchConfirm(to: account)
                                    }
                                }
                            } label: {
                                Label("批量确认到账户", systemImage: "checkmark.circle.on.circle")
                                    .font(FinFlowFont.strong)
                                    .foregroundStyle(FinFlowColor.brandInk)
                            }
                            .accessibilityIdentifier("pending.batchConfirm")
                        }
                        if let errorMessage {
                            Text(LocalizedStringKey(errorMessage))
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.expense)
                        }
                        ForEach(pending) { item in
                            pendingCard(item)
                        }
                    }
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.groupSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("待确认交易")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("pending.done")
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private func pendingCard(_ item: PendingItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.source.title)
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Spacer()
                if let amount = item.parsedAmount {
                    Text("\(item.parsedDirection == .income ? "+" : "-")\(FinFlowFormat.money(amount))")
                        .font(.system(size: 18, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(item.parsedDirection == .income ? FinFlowColor.income : FinFlowColor.expense)
                }
            }
            Text(item.reason.title)
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
            if let merchant = item.parsedMerchant, !merchant.isEmpty {
                LabeledContent("商户", value: merchant)
                    .font(FinFlowFont.caption)
            } else if let payment = item.parsedPaymentMethod, !payment.isEmpty {
                LabeledContent("支付方式", value: payment)
                    .font(FinFlowFont.caption)
            }
            if let tail = item.parsedTail, !tail.isEmpty {
                LabeledContent("卡号尾号", value: tail)
                    .font(FinFlowFont.caption)
            }
            if let time = item.parsedTime {
                LabeledContent("时间", value: FinFlowFormat.longDate(time))
                    .font(FinFlowFont.caption)
            }
            Text(item.ocrTextRedacted ?? item.rawTextRedacted)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .lineLimit(3)

            HStack(spacing: 12) {
                Menu {
                    if accounts.isEmpty {
                        Text("请先添加账户")
                    }
                    ForEach(accounts) { account in
                        Button(account.name) {
                            confirm(item, account: account, category: nil)
                        }
                    }
                } label: {
                    Text("确认到账户")
                        .font(FinFlowFont.strong)
                        .foregroundStyle(FinFlowColor.onBrand)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .background(
                            Capsule(style: .continuous).fill(FinFlowColor.brand)
                        )
                }
                .disabled(accounts.isEmpty || (item.parsedAmount ?? 0) <= 0)
                .accessibilityIdentifier("pending.confirm.\(item.id.uuidString)")

                Menu {
                    ForEach(categories) { category in
                        Button(category.name) {
                            if let account = accounts.first {
                                confirm(item, account: account, category: category)
                            }
                        }
                    }
                } label: {
                    Text("改分类并确认")
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .background(
                            Capsule(style: .continuous).fill(FinFlowColor.surfaceMuted)
                        )
                }
                .disabled(accounts.isEmpty || (item.parsedAmount ?? 0) <= 0)

                Button {
                    FinFlowAutoRecordEngine.ignorePending(item, in: modelContext)
                } label: {
                    Text("忽略")
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(minHeight: 38)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pending.ignore.\(item.id.uuidString)")
            }
        }
        .padding(16)
        .ffInputCard()
    }

    private func confirm(_ item: PendingItem, account: Account, category: Category?) {
        errorMessage = nil
        guard (item.parsedAmount ?? 0) > 0 else {
            errorMessage = "这条记录没有识别到金额，请忽略后重新导入"
            return
        }
        do {
            try FinFlowAutoRecordEngine.confirmPending(
                item,
                accountID: account.id,
                categoryID: category?.id,
                in: modelContext
            )
            FinFlowHaptics.success()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func batchConfirm(to account: Account) {
        errorMessage = nil
        do {
            for item in pending where (item.parsedAmount ?? 0) > 0 {
                try FinFlowAutoRecordEngine.confirmPending(item, accountID: account.id, in: modelContext)
            }
            FinFlowHaptics.success()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Balance calibration

struct BalanceCalibrationView: View {
    let accountID: UUID

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query private var transactions: [Transaction]
    @Query private var transfers: [Transfer]
    @State private var actualText = ""
    @State private var adjustment: BalanceAdjustment?
    @State private var errorMessage: String?

    private var account: Account? { accounts.first(where: { $0.id == accountID }) }

    private var expectedBalance: Decimal {
        guard let account else { return 0 }
        let balances = FinanceCalculator.balances(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        return balances[account.id] ?? account.initialBalance
    }

    private var difference: Decimal? {
        guard let actual = FinFlowFormat.parseAmount(actualText) else { return nil }
        return actual - expectedBalance
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let account {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(account.name)
                                .font(FinFlowFont.title)
                                .foregroundStyle(FinFlowColor.ink)
                            LabeledContent("系统计算余额", value: FinFlowFormat.money(expectedBalance))
                            LabeledContent(
                                "上次校准",
                                value: account.lastCalibratedAt.map { FinFlowFormat.relativeDay($0) } ?? "未校准"
                            )
                            LabeledContent("数据来源", value: account.dataSource.title)
                        }
                        .font(FinFlowFont.body)
                        .padding(16)
                        .ffInputCard()

                        VStack(alignment: .leading, spacing: 10) {
                            Text("实际余额")
                                .font(FinFlowFont.label)
                                .foregroundStyle(FinFlowColor.ink)
                            TextField("输入银行或钱包显示的实际余额", text: $actualText)
                                .font(FinFlowFont.body)
                                .monospacedDigit()
                                .keyboardType(.numbersAndPunctuation)
                                .padding(.horizontal, 14)
                                .frame(height: 50)
                                .background(
                                    RoundedRectangle(cornerRadius: FinFlowRadius.input, style: .continuous)
                                        .fill(FinFlowColor.surfaceMuted)
                                )
                                .accessibilityIdentifier("calibrate.actual")
                            if let difference {
                                Text(difference == 0
                                     ? "与系统余额一致，无需调整"
                                     : "差额 \(difference > 0 ? "+" : "")\(FinFlowFormat.money(difference))，将生成一笔「余额校准」流水")
                                    .font(FinFlowFont.caption)
                                    .foregroundStyle(FinFlowColor.textSecondary)
                            }
                            if let errorMessage {
                                Text(LocalizedStringKey(errorMessage))
                                    .font(FinFlowFont.caption)
                                    .foregroundStyle(FinFlowColor.expense)
                            }
                        }
                        .padding(16)
                        .ffInputCard()

                        if let adjustment {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("校准完成", systemImage: "checkmark.circle.fill")
                                    .font(FinFlowFont.strong)
                                    .foregroundStyle(FinFlowColor.brandInk)
                                Text("系统 \(FinFlowFormat.money(adjustment.expectedBalance)) → 实际 \(FinFlowFormat.money(adjustment.actualBalance))")
                                    .font(FinFlowFont.caption)
                                    .foregroundStyle(FinFlowColor.ink)
                                Text(adjustment.difference == 0 ? "没有差额" : "生成校准流水 \(FinFlowFormat.money(adjustment.difference))")
                                    .font(FinFlowFont.caption)
                                    .foregroundStyle(FinFlowColor.textSecondary)
                            }
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .ffInputCard()
                        } else {
                            Button {
                                calibrate()
                            } label: {
                                Text("确认校准")
                                    .font(FinFlowFont.strong)
                                    .foregroundStyle(FinFlowColor.onBrand)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 52)
                                    .background(
                                        RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                            .fill(FinFlowColor.brand)
                                    )
                            }
                            .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                            .disabled(difference == nil)
                            .opacity(difference == nil ? 0.4 : 1)
                            .accessibilityIdentifier("calibrate.confirm")
                        }
                    } else {
                        Text("找不到这个账户")
                            .font(FinFlowFont.body)
                            .foregroundStyle(FinFlowColor.textSecondary)
                    }
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.groupSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("校准余额")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("calibrate.done")
                }
            }
            .onAppear {
                if actualText.isEmpty, account != nil {
                    actualText = Self.amountText(expectedBalance)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private static func amountText(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSDecimalNumber(decimal: amount)) ?? amount.description
    }

    private func calibrate() {
        errorMessage = nil
        guard let account, let actual = FinFlowFormat.parseAmount(actualText) else {
            errorMessage = "请输入有效的余额"
            return
        }
        do {
            adjustment = try FinFlowAutoRecordEngine.calibrate(account: account, actualBalance: actual, in: modelContext)
            FinFlowHaptics.success()
        } catch {
            errorMessage = "校准失败，请稍后重试"
        }
    }
}

// MARK: - Card tail mappings

struct CardTailMappingView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \CardTailMapping.createdAt) private var mappings: [CardTailMapping]
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    @State private var showAdd = false
    @State private var bankName = ""
    @State private var tail = ""
    @State private var accountID: UUID?
    @State private var smsSender = ""
    @State private var mergeToMain = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(mappings) { mapping in
                        mappingRow(mapping)
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            modelContext.delete(mappings[index])
                        }
                        try? modelContext.save()
                    }
                } header: {
                    Text("尾号映射")
                } footer: {
                    Text("短信会按卡号后四位精确匹配账户；同一银行的多张卡分别登记尾号。缺失或未登记的尾号不会自动入账。")
                }

                Section("新增映射") {
                    TextField("银行名称", text: $bankName)
                        .accessibilityIdentifier("mapping.bank")
                    TextField("卡号后四位", text: $tail)
                        .keyboardType(.numberPad)
                        .onChange(of: tail) { _, newValue in
                            let digits = String(newValue.filter(\.isNumber).prefix(4))
                            if digits != newValue { tail = digits }
                        }
                        .accessibilityIdentifier("mapping.tail")
                    Picker("绑定账户", selection: $accountID) {
                        Text("选择账户").tag(UUID?.none)
                        ForEach(accounts) { account in
                            Text(account.name).tag(UUID?.some(account.id))
                        }
                    }
                    .accessibilityIdentifier("mapping.account")
                    TextField("短信发送号码（可选）", text: $smsSender)
                        .keyboardType(.numberPad)
                        .accessibilityIdentifier("mapping.sender")
                    Toggle("合并到主账户", isOn: $mergeToMain)
                    if let errorMessage {
                        Text(LocalizedStringKey(errorMessage))
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }
                    Button("添加尾号映射") {
                        addMapping()
                    }
                    .disabled(bankName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || tail.count != 4 || accountID == nil)
                    .accessibilityIdentifier("mapping.add")
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("尾号映射")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("mapping.done")
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private func mappingRow(_ mapping: CardTailMapping) -> some View {
        let account = accounts.first(where: { $0.id == mapping.accountID })
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(mapping.bankName)
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                Spacer()
                Text("尾号 \(mapping.tailNumber)")
                    .font(FinFlowFont.label)
                    .monospacedDigit()
                    .foregroundStyle(FinFlowColor.ink)
            }
            Text("\(account?.name ?? "账户已删除")\(mapping.mergeToMainAccount ? " · 合并到主账户" : "")\(mapping.smsSender.map { " · 发送号码 \($0)" } ?? "")")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
        }
        .padding(.vertical, 4)
    }

    private func addMapping() {
        errorMessage = nil
        guard let selectedAccountID = accountID,
              let account = accounts.first(where: { $0.id == selectedAccountID }) else { return }
        let trimmedBank = bankName.trimmingCharacters(in: .whitespacesAndNewlines)
        let conflict = mappings.first(where: { mapping in
            mapping.tailNumber == tail && !(mapping.accountID == selectedAccountID && mapping.bankName == trimmedBank)
        })
        if let conflict {
            let owner = accounts.first(where: { $0.id == conflict.accountID })?.name ?? "其他账户"
            errorMessage = "尾号 \(tail) 已绑定到「\(owner)」"
            return
        }
        let sender = smsSender.trimmingCharacters(in: .whitespacesAndNewlines)
        modelContext.insert(
            CardTailMapping(
                bankName: trimmedBank,
                tailNumber: tail,
                accountID: selectedAccountID,
                cardType: account.type.cardFaceTitle,
                smsSender: sender.isEmpty ? nil : sender,
                mergeToMainAccount: mergeToMain
            )
        )
        if (account.lastFourDigits ?? "").isEmpty {
            account.lastFourDigits = tail
        }
        if (account.bankName ?? "").isEmpty {
            account.bankName = trimmedBank
        }
        try? modelContext.save()
        FinFlowHaptics.success()
        bankName = ""
        tail = ""
        accountID = nil
        smsSender = ""
        mergeToMain = false
    }
}

// MARK: - Shortcut setup guide

struct ShortcutGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    guideCard(
                        title: "银行卡短信自动化",
                        symbol: "message.badge",
                        steps: [
                            "打开「快捷指令」→「自动化」→ 新建个人自动化。",
                            "选择「信息」触发器（若系统提供），发送者填写银行短信号码，例如 95555。",
                            "添加操作「App」→ 选择 FinFlow →「通过短信自动化记录银行卡消费」。",
                            "把短信内容变量传入「短信内容」，发送号码传入「发送号码」。",
                            "运行方式选择立即运行；若系统限制后台运行，会等到打开 FinFlow 后再执行或进入待确认。"
                        ]
                    )

                    guideCard(
                        title: "支付后截图记账",
                        symbol: "viewfinder",
                        steps: [
                            "在 iOS 27+ 可尝试「截屏时」自动化；旧系统请用「共享」菜单或快捷指令 App 手动运行。",
                            "添加操作「App」→ FinFlow →「支付后截个图，自动记一笔」。",
                            "把截图图片传入「订单截图」。",
                            "识别成功会直接入账；尾号缺失、无法匹配账户或识别失败时进入「待确认交易」。",
                            "同一张截图再次触发会被图片哈希去重，不会重复入账。"
                        ]
                    )

                    guideCard(
                        title: "微信 / 支付宝账单兜底",
                        symbol: "doc.text",
                        steps: [
                            "在微信或支付宝内导出近 1~3 个月官方账单 CSV。",
                            "回到 FinFlow 的「消费自动记录」→ 点击「导入微信账单」或「导入支付宝账单」。",
                            "导入前会显示新增 / 重复 / 失败数量，确认后才写入。",
                            "交易单号优先去重；没有单号时使用时间 + 金额 + 对方 + 账户的弱去重。"
                        ]
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        Label("数据边界", systemImage: "lock.shield")
                            .font(FinFlowFont.strong)
                            .foregroundStyle(FinFlowColor.ink)
                        Text("FinFlow 不会后台读取微信、支付宝或银行 App 的数据，也不会读取系统短信收件箱或其他 App 的通知。账单文件、短信文本与截图只在你主动触发时由本机解析；原始文件不保存、不上传。")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                    .ffInputCard()
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.groupSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("快捷指令配置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("guide.done")
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private func guideCard(title: String, symbol: String, steps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(LocalizedStringKey(title), systemImage: symbol)
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.ink)
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 8) {
                    Text("\(index + 1)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(FinFlowColor.brandInk)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(FinFlowColor.brandInk.opacity(0.10)))
                    Text(step)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ffInputCard()
    }
}
