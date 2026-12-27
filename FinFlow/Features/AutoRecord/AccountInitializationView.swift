import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// First-time account initialization ("baseline"). The user picks the type,
/// name and initial balance; bank cards also register their last four digits
/// (with collision detection). A confirmation step writes the account and the
/// mapping, then WeChat / Alipay can import an official bill file as the
/// completeness fallback, or skip.
struct AccountInitializationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \CardTailMapping.createdAt) private var mappings: [CardTailMapping]

    private enum Step { case form, confirm, done }

    @State private var step: Step = .form
    @State private var type: AccountType = .debitCard
    @State private var name = ""
    @State private var balanceText = "0"
    @State private var bankName = ""
    @State private var tail = ""
    @State private var smsSender = ""
    @State private var errorMessage: String?
    @State private var createdAccountID: UUID?
    @State private var showImporter = false
    @State private var preview: BillImportPreview?
    @State private var importError: String?

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedBank: String {
        bankName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsedBalance: Decimal? {
        FinFlowFormat.parseAmount(balanceText)
    }

    private var isBankStyle: Bool { type.isBankCardStyle }

    private var canContinue: Bool {
        guard !trimmedName.isEmpty, parsedBalance != nil else { return false }
        if isBankStyle {
            return !trimmedBank.isEmpty && tail.count == 4
        }
        return true
    }

    private var createdAccount: Account? {
        guard let createdAccountID else { return nil }
        return accounts.first(where: { $0.id == createdAccountID })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch step {
                    case .form:
                        formStep
                    case .confirm:
                        confirmStep
                    case .done:
                        doneStep
                    }
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.groupSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle(titleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if step == .form {
                        Button("取消") { dismiss() }
                            .accessibilityIdentifier("init.cancel")
                    } else if step == .confirm {
                        Button("返回") { step = .form }
                            .accessibilityIdentifier("init.back")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if step == .done {
                        Button("完成") { dismiss() }
                            .accessibilityIdentifier("init.done")
                    }
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.commaSeparatedText, .plainText, .data],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
            .sheet(item: $preview) { preview in
                BillImportPreviewView(preview: preview)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private var titleText: String {
        switch step {
        case .form: "初始化账户"
        case .confirm: "确认初始化"
        case .done: "账户已初始化"
        }
    }

    // MARK: Form

    private var formStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text("账户类型")
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                Picker("账户类型", selection: $type) {
                    ForEach(AccountType.allCases) { option in
                        Label(LocalizedStringKey(option.title), systemImage: option.symbolName).tag(option)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("init.type")

                TextField("账户名称", text: $name)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(RoundedRectangle(cornerRadius: FinFlowRadius.input, style: .continuous).fill(FinFlowColor.surfaceMuted))
                    .accessibilityIdentifier("init.name")

                TextField("初始余额", text: $balanceText)
                    .keyboardType(.decimalPad)
                    .monospacedDigit()
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(RoundedRectangle(cornerRadius: FinFlowRadius.input, style: .continuous).fill(FinFlowColor.surfaceMuted))
                    .accessibilityIdentifier("init.balance")
            }
            .padding(16)
            .ffInputCard()

            if isBankStyle {
                VStack(alignment: .leading, spacing: 12) {
                    Text("银行卡尾号映射")
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    TextField("银行名称，例如 招商银行", text: $bankName)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(RoundedRectangle(cornerRadius: FinFlowRadius.input, style: .continuous).fill(FinFlowColor.surfaceMuted))
                        .accessibilityIdentifier("init.bank")
                    TextField("卡号后四位", text: $tail)
                        .keyboardType(.numberPad)
                        .monospacedDigit()
                        .onChange(of: tail) { _, newValue in
                            let digits = String(newValue.filter(\.isNumber).prefix(4))
                            if digits != newValue { tail = digits }
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(RoundedRectangle(cornerRadius: FinFlowRadius.input, style: .continuous).fill(FinFlowColor.surfaceMuted))
                        .accessibilityIdentifier("init.tail")
                    TextField("短信发送号码（可选，例如 95555）", text: $smsSender)
                        .keyboardType(.numberPad)
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(RoundedRectangle(cornerRadius: FinFlowRadius.input, style: .continuous).fill(FinFlowColor.surfaceMuted))
                        .accessibilityIdentifier("init.sender")
                    Text("同一银行多张卡请分别登记各自尾号；尾号缺失的短信不会自动归户。")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
                .padding(16)
                .ffInputCard()
            } else if type == .wechat || type == .alipay {
                VStack(alignment: .leading, spacing: 8) {
                    Label("历史账单导入", systemImage: "doc.text")
                        .font(FinFlowFont.strong)
                        .foregroundStyle(FinFlowColor.ink)
                    Text("确认初始化后，可导入近 1~3 个月的官方 \(type == .wechat ? "微信" : "支付宝")账单 CSV 作为完整性兜底，也可以跳过。")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .ffInputCard()
            }

            if let errorMessage {
                Text(LocalizedStringKey(errorMessage))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.expense)
            }

            Button {
                errorMessage = nil
                guard canContinue else {
                    errorMessage = isBankStyle ? "请填写账户名称、初始余额、银行名称和 4 位尾号" : "请填写账户名称和初始余额"
                    return
                }
                step = .confirm
            } label: {
                Text("下一步")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.onBrand)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous).fill(FinFlowColor.brand))
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97))
            .disabled(!canContinue)
            .opacity(canContinue ? 1 : 0.4)
            .accessibilityIdentifier("init.next")
        }
    }

    // MARK: Confirm

    private var confirmStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("将初始化以下基线")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.ink)
                LabeledContent("账户", value: trimmedName)
                LabeledContent("类型", value: type.title)
                LabeledContent("初始余额", value: FinFlowFormat.money(parsedBalance ?? 0))
                if isBankStyle {
                    LabeledContent("银行", value: trimmedBank)
                    LabeledContent("尾号映射", value: "尾号 \(tail) → \(trimmedName)")
                    if !smsSender.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        LabeledContent("短信发送号码", value: smsSender)
                    }
                }
                Text(isBankStyle
                     ? "初始化后，带该尾号的短信会精确记到这个账户。"
                     : "初始化后可导入官方账单，或手动记录并校准余额。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }
            .font(FinFlowFont.body)
            .padding(16)
            .ffInputCard()

            if let errorMessage {
                Text(LocalizedStringKey(errorMessage))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.expense)
            }

            Button {
                createAccount()
            } label: {
                Text("确认初始化")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.onBrand)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous).fill(FinFlowColor.brand))
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97))
            .accessibilityIdentifier("init.confirm")
        }
    }

    // MARK: Done

    private var doneStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Label("初始化完成", systemImage: "checkmark.circle.fill")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.brandInk)
                if let account = createdAccount {
                    LabeledContent("账户", value: account.name)
                    LabeledContent("当前来源", value: account.dataSource.title)
                    LabeledContent(
                        "上次同步",
                        value: account.lastSyncedAt.map { FinFlowFormat.relativeDay($0) } ?? "尚未同步"
                    )
                    LabeledContent(
                        "余额校准",
                        value: account.lastCalibratedAt == nil ? "未校准" : "已校准"
                    )
                }
            }
            .font(FinFlowFont.body)
            .padding(16)
            .ffInputCard()

            if let account = createdAccount, account.type == .wechat || account.type == .alipay {
                Button {
                    showImporter = true
                } label: {
                    Label(
                        account.type == .wechat ? "导入微信账单" : "导入支付宝账单",
                        systemImage: "doc.text"
                    )
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous).fill(FinFlowColor.surfaceMuted))
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                .accessibilityIdentifier("init.importBill")
            }

            if let importError {
                Text(LocalizedStringKey(importError))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.expense)
            }

            Button {
                dismiss()
            } label: {
                Text("完成")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.onBrand)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous).fill(FinFlowColor.brand))
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97))
            .accessibilityIdentifier("init.finish")
        }
    }

    // MARK: Actions

    private func createAccount() {
        errorMessage = nil
        guard let balance = parsedBalance else {
            errorMessage = "请输入有效的初始余额"
            return
        }
        let trimmedTail = tail.trimmingCharacters(in: .whitespacesAndNewlines)
        if isBankStyle {
            guard trimmedTail.count == 4, !trimmedBank.isEmpty else {
                errorMessage = "请填写银行名称和 4 位尾号"
                return
            }
            // Tail collision across mappings and legacy accounts.
            if let conflict = mappings.first(where: { $0.tailNumber == trimmedTail }) {
                let owner = accounts.first(where: { $0.id == conflict.accountID })?.name ?? conflict.bankName
                errorMessage = "尾号 \(trimmedTail) 已绑定到「\(owner)」，请检查是否重复登记"
                return
            }
            if let legacy = accounts.first(where: {
                $0.type.isBankCardStyle
                    && String(($0.lastFourDigits ?? "").filter(\.isNumber).suffix(4)) == trimmedTail
                    && $0.routingBankName.contains(trimmedBank)
            }) {
                errorMessage = "尾号 \(trimmedTail) 已绑定到「\(legacy.name)」，请检查是否重复登记"
                return
            }
        }

        let issuer = isBankStyle ? CardIssuerRegistry.match(name: trimmedBank) : nil
        let resolvedBankName = issuer?.localizedName ?? trimmedBank
        let theme = CardThemeID.defaultTheme(for: type, issuer: issuer)
        let colorHex: String
        switch type {
        case .alipay: colorHex = "#1F7CFF"
        case .wechat: colorHex = "#12BE63"
        case .cash: colorHex = "#F59E0B"
        case .investment: colorHex = "#2A57D6"
        case .paypal: colorHex = "#1E4FA8"
        case .custom: colorHex = "#2E3134"
        case .debitCard, .creditCard, .bankCard: colorHex = "#2E3134"
        }
        let nextSortOrder = (accounts.map { $0.sortOrder ?? 0 }.max() ?? -1) + 1
        let account = Account(
            name: trimmedName,
            type: type,
            initialBalance: balance,
            icon: type.symbolName,
            colorHex: colorHex,
            note: "",
            lastFourDigits: isBankStyle ? trimmedTail : nil,
            currencyCode: "CNY",
            connectionStatus: .manual,
            providerName: "Manual",
            lastSyncedAt: nil,
            lastBalance: nil,
            dataFreshness: .manual,
            creditLimit: nil,
            isHidden: false,
            isDefaultAccount: accounts.isEmpty,
            sortOrder: nextSortOrder,
            cardIssuerID: issuer?.id,
            customIssuerName: issuer == nil && isBankStyle && !trimmedBank.isEmpty ? trimmedBank : nil,
            cardNetworkRaw: nil,
            cardThemeID: theme.rawValue,
            cardArtworkData: nil,
            autoRecordEnabled: true,
            bankName: isBankStyle ? resolvedBankName : nil,
            lastCalibratedAt: Date(),
            dataSourceRaw: FinFlowAccountDataSource.manual.rawValue
        )
        modelContext.insert(account)

        if isBankStyle {
            let sender = smsSender.trimmingCharacters(in: .whitespacesAndNewlines)
            modelContext.insert(
                CardTailMapping(
                    bankName: resolvedBankName,
                    tailNumber: trimmedTail,
                    accountID: account.id,
                    cardType: type.cardFaceTitle,
                    smsSender: sender.isEmpty ? nil : sender,
                    mergeToMainAccount: false
                )
            )
        }

        do {
            try modelContext.save()
            createdAccountID = account.id
            errorMessage = nil
            step = .done
            FinFlowHaptics.success()
        } catch {
            modelContext.rollback()
            errorMessage = "初始化失败，请稍后重试"
        }
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        importError = nil
        guard let account = createdAccount else { return }
        switch result {
        case .failure:
            importError = "无法读取账单文件"
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessing = url.startAccessingSecurityScopedResource()
            defer {
                if accessing { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                let source: FinFlowImportSource = account.type == .alipay ? .alipayBill : .wechatBill
                preview = try FinFlowAutoRecordEngine.previewBill(
                    data: data,
                    source: source,
                    fileName: url.lastPathComponent,
                    accountID: account.id,
                    in: modelContext
                )
            } catch let error as BillParseError {
                importError = error.message
            } catch {
                importError = "账单解析失败，请确认是官方导出的 CSV 文件"
            }
        }
    }
}
