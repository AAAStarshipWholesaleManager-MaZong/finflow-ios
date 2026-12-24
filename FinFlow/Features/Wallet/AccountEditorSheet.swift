import SwiftData
import SwiftUI

enum AccountEditorTarget: Identifiable {
    case new
    case edit(Account)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let account): "edit-\(account.id.uuidString)"
        }
    }

    var account: Account? {
        if case .edit(let account) = self { return account }
        return nil
    }
}

struct AccountEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let target: AccountEditorTarget

    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    @State private var name: String
    @State private var type: AccountType
    @State private var balanceText: String
    @State private var colorHex: String
    @State private var note: String
    @State private var tailDigits: String
    @State private var creditLimitText: String
    @State private var errorMessage: String?

    private static let colorChoices: [(name: String, hex: String)] = [
        ("石墨黑", "#2E3134"),
        ("深海蓝", "#172554"),
        ("墨绿色", "#1F6F60"),
        ("银灰色", "#94A3B8")
    ]

    init(target: AccountEditorTarget) {
        self.target = target
        if let account = target.account {
            _name = State(initialValue: account.name)
            _type = State(initialValue: account.type)
            _balanceText = State(initialValue: Self.editableAmountText(account.initialBalance))
            _colorHex = State(initialValue: account.colorHex)
            _note = State(initialValue: account.note)
            _tailDigits = State(initialValue: account.lastFourDigits ?? "")
            _creditLimitText = State(initialValue: account.creditLimit.map(Self.editableAmountText) ?? "")
        } else {
            _name = State(initialValue: "")
            _type = State(initialValue: .debitCard)
            _balanceText = State(initialValue: "0")
            _colorHex = State(initialValue: "#2E3134")
            _note = State(initialValue: "")
            _tailDigits = State(initialValue: "")
            _creditLimitText = State(initialValue: "")
        }
    }

    private var isEditing: Bool {
        target.account != nil
    }

    private var account: Account? {
        target.account
    }

    private var reportCurrencyCode: String {
        let code = profiles.first?.currencyCode.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return code.isEmpty ? "CNY" : code.uppercased()
    }

    private var currencyCode: String {
        account?.displayCurrencyCode ?? reportCurrencyCode
    }

    private var parsedBalance: Decimal? {
        let trimmed = balanceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "-" { return 0 }
        return FinFlowFormat.parseAmount(trimmed)
    }

    private var parsedCreditLimit: Decimal? {
        let trimmed = creditLimitText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        guard let value = FinFlowFormat.parseAmount(trimmed), value > 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && parsedBalance != nil
            && (type != .creditCard || creditLimitText.isEmpty || parsedCreditLimit != nil)
    }

    private var supportsThemePicker: Bool {
        switch type {
        case .debitCard, .bankCard, .custom: true
        default: false
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("账户名称") {
                    TextField("例如：招商银行储蓄卡", text: $name)
                        .font(FinFlowFont.body)
                        .foregroundStyle(FinFlowColor.ink)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("account.name")
                }

                Section("账户类型") {
                    Picker("账户类型", selection: $type) {
                        ForEach(AccountType.allCases) { option in
                            Label(option.title, systemImage: option.symbolName).tag(option)
                        }
                    }
                    .accessibilityIdentifier("account.type")
                }

                Section {
                    HStack(spacing: FinFlowLayout.tightSpacing) {
                        Text("¥")
                            .font(FinFlowFont.body)
                            .foregroundStyle(FinFlowColor.textSecondary)
                        TextField("0", text: $balanceText)
                            .font(FinFlowFont.body)
                            .monospacedDigit()
                            .foregroundStyle(FinFlowColor.ink)
                            .keyboardType(.numbersAndPunctuation)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("account.balance")
                    }

                    if type == .creditCard {
                        HStack(spacing: FinFlowLayout.tightSpacing) {
                            Text("¥")
                                .font(FinFlowFont.body)
                                .foregroundStyle(FinFlowColor.textSecondary)
                            TextField("信用额度", text: $creditLimitText)
                                .font(FinFlowFont.body)
                                .monospacedDigit()
                                .foregroundStyle(FinFlowColor.ink)
                                .keyboardType(.decimalPad)
                                .accessibilityIdentifier("account.creditLimit")
                        }
                    }
                } header: {
                    Text(type == .creditCard ? "当前欠款与信用额度" : "初始余额")
                } footer: {
                    if type == .creditCard {
                        Text("信用卡欠款填负数，例如 -1200。已用额度与待还款金额会按负债计算，不会增加总资产。")
                    } else {
                        Text("记录第一笔账单之前的余额。之后的所有收支会自动更新当前余额。")
                    }
                }

                Section {
                    LabeledContent("账户币种", value: currencyCode)
                    HStack(spacing: FinFlowLayout.tightSpacing) {
                        Text("尾号")
                            .font(FinFlowFont.body)
                            .foregroundStyle(FinFlowColor.ink)
                        Spacer()
                        TextField("后 4 位", text: $tailDigits)
                            .font(FinFlowFont.body)
                            .monospacedDigit()
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.numberPad)
                            .accessibilityIdentifier("account.tail")
                    }
                } header: {
                    Text("卡片信息")
                } footer: {
                    Text("只保存必要的脱敏尾号，最多 4 位数字。不要填写完整卡号、有效期、CVV、网银或支付密码。多币种汇率服务尚未配置，当前账本以报表币种记账。")
                }

                if supportsThemePicker {
                    Section("卡片主题") {
                        HStack(spacing: FinFlowLayout.groupSpacing) {
                            ForEach(Self.colorChoices.indices, id: \.self) { index in
                                let choice = Self.colorChoices[index]
                                Button {
                                    colorHex = choice.hex
                                    FinFlowHaptics.selection()
                                } label: {
                                    VStack(spacing: 6) {
                                        Circle()
                                            .fill(Color(hexString: choice.hex))
                                            .frame(width: 30, height: 30)
                                            .overlay(
                                                Circle()
                                                    .strokeBorder(FinFlowColor.ink, lineWidth: colorHex == choice.hex ? 2 : 0)
                                                    .padding(-4)
                                            )
                                            .frame(width: 40, height: 40)
                                        Text(choice.name)
                                            .font(.caption2)
                                            .foregroundStyle(FinFlowColor.textSecondary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("卡片主题 \(choice.name)")
                                .accessibilityAddTraits(colorHex == choice.hex ? .isSelected : [])
                            }
                        }
                    }
                }

                Section("别名（可选）") {
                    TextField("例如：工资卡、日常小额支付", text: $note)
                        .font(FinFlowFont.body)
                        .foregroundStyle(FinFlowColor.ink)
                        .accessibilityIdentifier("account.note")
                }

                if let account {
                    Section("连接状态") {
                        LabeledContent("服务", value: account.providerDisplayName)
                        LabeledContent("状态", value: account.connectionStatus.title)
                        if let synced = account.lastSyncedAt {
                            LabeledContent("上次同步", value: FinFlowFormat.relativeDay(synced))
                        }
                    } footer: {
                        Text("手动账户的余额来自本机账本。真实银行或钱包连接需要在服务端授权配置后才能使用，当前不会伪造连接。")
                    }
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isEditing ? "编辑账户" : "新增账户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .accessibilityIdentifier("account.cancel")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") { save() }
                        .disabled(!canSave)
                        .accessibilityIdentifier("account.save")
                }
            }
            .onChange(of: balanceText) { _, newValue in
                let sanitised = Self.sanitiseSignedAmount(newValue)
                if sanitised != newValue {
                    balanceText = sanitised
                }
            }
            .onChange(of: creditLimitText) { _, newValue in
                let sanitised = FinFlowFormat.sanitizeAmountInput(newValue)
                if sanitised != newValue {
                    creditLimitText = sanitised
                }
            }
            .onChange(of: tailDigits) { _, newValue in
                let digits = String(newValue.filter { $0.isNumber }.prefix(4))
                if digits != newValue {
                    tailDigits = digits
                }
            }
            .onChange(of: note) { _, newValue in
                if newValue.count > 40 {
                    note = String(newValue.prefix(40))
                }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(24)
            .presentationBackground(FinFlowColor.groupedBackground)
        }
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

    private static func sanitiseSignedAmount(_ input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let isNegative = trimmed.hasPrefix("-")
        let digits = isNegative ? String(trimmed.dropFirst()) : input
        let sanitised = FinFlowFormat.sanitizeAmountInput(digits)
        guard isNegative else { return sanitised }
        return "-" + sanitised
    }

    private func defaultColorHex(for type: AccountType) -> String {
        switch type {
        case .alipay: "#2563EB"
        case .wechat: "#10B981"
        case .paypal: "#1E4FA8"
        case .cash: "#F59E0B"
        case .creditCard: "#2E3134"
        case .investment: "#1F6F60"
        case .debitCard, .bankCard, .custom: "#2E3134"
        }
    }

    private func save() {
        guard canSave, let balance = parsedBalance else { return }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTail = tailDigits.isEmpty ? nil : tailDigits
        let limit = type == .creditCard ? parsedCreditLimit : nil
        let color: String
        if supportsThemePicker {
            color = colorHex
        } else if let existing = account {
            color = existing.type == type ? existing.colorHex : defaultColorHex(for: type)
        } else {
            color = defaultColorHex(for: type)
        }

        if let account {
            account.name = trimmedName
            account.type = type
            account.initialBalance = balance
            account.icon = type.symbolName
            account.colorHex = color
            account.note = trimmedNote
            account.lastFourDigits = trimmedTail
            account.creditLimit = limit
        } else {
            let nextSortOrder = (accounts.map { $0.sortOrder ?? 0 }.max() ?? -1) + 1
            let newAccount = Account(
                name: trimmedName,
                type: type,
                initialBalance: balance,
                icon: type.symbolName,
                colorHex: color,
                note: trimmedNote,
                lastFourDigits: trimmedTail,
                currencyCode: reportCurrencyCode,
                connectionStatus: .manual,
                providerName: "Manual",
                lastSyncedAt: nil,
                lastBalance: nil,
                dataFreshness: .manual,
                creditLimit: limit,
                isHidden: false,
                isDefaultAccount: accounts.isEmpty,
                sortOrder: nextSortOrder
            )
            modelContext.insert(newAccount)
        }

        do {
            try modelContext.save()
            FinFlowHaptics.success()
            dismiss()
        } catch {
            modelContext.rollback()
            errorMessage = "保存账户失败，请稍后重试。"
        }
    }
}
