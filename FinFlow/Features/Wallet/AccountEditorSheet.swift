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
    @State private var currencyCode: String
    @State private var issuerID: String?
    @State private var customIssuerName: String
    @State private var network: CardNetwork
    @State private var themeID: CardThemeID
    @State private var artworkData: Data?
    @State private var errorMessage: String?
    @State private var showIssuerPicker = false
    @State private var showThemePicker = false

    private struct CurrencyOption: Identifiable {
        let code: String
        let name: String
        var id: String { code }
    }

    private static let currencyChoices: [CurrencyOption] = [
        CurrencyOption(code: "CNY", name: "人民币"),
        CurrencyOption(code: "USD", name: "美元"),
        CurrencyOption(code: "HKD", name: "港币"),
        CurrencyOption(code: "TWD", name: "新台币"),
        CurrencyOption(code: "EUR", name: "欧元"),
        CurrencyOption(code: "GBP", name: "英镑"),
        CurrencyOption(code: "JPY", name: "日元"),
        CurrencyOption(code: "SGD", name: "新加坡元"),
        CurrencyOption(code: "KRW", name: "韩元"),
        CurrencyOption(code: "AUD", name: "澳元"),
        CurrencyOption(code: "CAD", name: "加元"),
        CurrencyOption(code: "THB", name: "泰铢"),
        CurrencyOption(code: "MYR", name: "马来西亚林吉特"),
        CurrencyOption(code: "PHP", name: "菲律宾比索"),
        CurrencyOption(code: "IDR", name: "印尼盾"),
        CurrencyOption(code: "INR", name: "印度卢比")
    ]

    init(target: AccountEditorTarget) {
        self.target = target
        if let account = target.account {
            let existingCustom = account.customIssuerName ?? ""
            let issuer = CardIssuerRegistry.issuer(id: account.cardIssuerID)
                ?? (existingCustom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? CardIssuerRegistry.match(name: account.name)
                    : nil)
            _name = State(initialValue: account.name)
            _type = State(initialValue: account.type)
            _balanceText = State(initialValue: Self.editableAmountText(account.initialBalance))
            _colorHex = State(initialValue: account.colorHex)
            _note = State(initialValue: account.note)
            _tailDigits = State(initialValue: account.lastFourDigits ?? "")
            _creditLimitText = State(initialValue: account.creditLimit.map(Self.editableAmountText) ?? "")
            _currencyCode = State(initialValue: account.displayCurrencyCode)
            _issuerID = State(initialValue: account.cardIssuerID ?? issuer?.id)
            _customIssuerName = State(initialValue: existingCustom)
            _network = State(initialValue: CardNetwork(rawValue: account.cardNetworkRaw ?? "") ?? .unknown)
            _themeID = State(
                initialValue: account.cardThemeID.flatMap(CardThemeID.init(rawValue:))
                    ?? CardThemeID.defaultTheme(for: account.type, issuer: issuer)
            )
            _artworkData = State(initialValue: account.cardArtworkData)
        } else {
            _name = State(initialValue: "")
            _type = State(initialValue: .debitCard)
            _balanceText = State(initialValue: "0")
            _colorHex = State(initialValue: "#2E3134")
            _note = State(initialValue: "")
            _tailDigits = State(initialValue: "")
            _creditLimitText = State(initialValue: "")
            _currencyCode = State(initialValue: "CNY")
            _issuerID = State(initialValue: nil)
            _customIssuerName = State(initialValue: "")
            _network = State(initialValue: .unknown)
            _themeID = State(
                initialValue: CardThemeID.defaultTheme(for: .debitCard, issuer: nil)
            )
            _artworkData = State(initialValue: nil)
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

    private var selectedIssuer: CardIssuer? {
        CardIssuerRegistry.issuer(id: issuerID)
    }

    private var isBankCardStyle: Bool {
        type.isBankCardStyle
    }

    private var currencySymbol: String {
        switch currencyCode {
        case "CNY", "JPY": return "¥"
        case "USD": return "$"
        case "HKD": return "HK$"
        case "TWD": return "NT$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "SGD": return "S$"
        case "KRW": return "₩"
        case "AUD": return "A$"
        case "CAD": return "C$"
        case "THB": return "฿"
        case "MYR": return "RM"
        case "PHP": return "₱"
        case "IDR": return "Rp"
        case "INR": return "₹"
        default: return currencyCode
        }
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

    private var trimmedCustomIssuer: String? {
        let value = customIssuerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    /// Transient model used only to render the live card preview; it is never
    /// inserted into the SwiftData context.
    private var previewPresentation: BankCardPresentation {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let preview = Account(
            name: trimmedName.isEmpty ? "FinFlow" : trimmedName,
            type: type,
            initialBalance: parsedBalance ?? 0,
            icon: type.symbolName,
            colorHex: colorHex,
            note: note,
            lastFourDigits: tailDigits.isEmpty ? nil : tailDigits,
            currencyCode: currencyCode,
            connectionStatus: account?.connectionStatus ?? .manual,
            providerName: account?.providerName,
            lastSyncedAt: account?.lastSyncedAt,
            lastBalance: account?.lastBalance,
            dataFreshness: account?.dataFreshness ?? .manual,
            creditLimit: parsedCreditLimit,
            isHidden: account?.isHidden ?? false,
            isDefaultAccount: account?.isDefaultAccount ?? true,
            cardIssuerID: issuerID,
            customIssuerName: trimmedCustomIssuer,
            cardNetworkRaw: network == .unknown ? nil : network.rawValue,
            cardThemeID: themeID.rawValue,
            cardArtworkData: artworkData
        )
        return BankCardPresentation(
            account: preview,
            balance: parsedBalance ?? 0,
            isDefault: true
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                previewSection
                formSections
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
            .onAppear {
                if target.account == nil {
                    currencyCode = reportCurrencyCode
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
            .sheet(isPresented: $showIssuerPicker) {
                CardIssuerPickerView(selectedIssuerID: issuerID) { issuer in
                    applyIssuer(issuer)
                }
            }
            .sheet(isPresented: $showThemePicker) {
                CardThemePickerView(selection: $themeID, artworkData: $artworkData)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(24)
            .presentationBackground(FinFlowColor.groupedBackground)
        }
    }

    @ViewBuilder
    private var formSections: some View {
        nameSection
        typeSection
        amountSection
        cardSection
        aliasSection
        if let account {
            connectionSection(account)
        }
        if let errorMessage {
            errorSection(errorMessage)
        }
    }

    private var previewSection: some View {
        Section {
            BankCardView(presentation: previewPresentation)
                .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .accessibilityIdentifier("account.preview")
        }
    }

    private var nameSection: some View {
        Section("账户名称") {
            TextField("例如：招商银行储蓄卡", text: $name)
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("account.name")
        }
    }

    private var typeSection: some View {
        Section("账户类型") {
            Picker("账户类型", selection: $type) {
                ForEach(AccountType.allCases) { option in
                    Label(option.title, systemImage: option.symbolName).tag(option)
                }
            }
            .accessibilityIdentifier("account.type")
        }
    }

    private var amountSection: some View {
        Section {
            HStack(spacing: FinFlowLayout.tightSpacing) {
                Text(currencySymbol)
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
                    Text(currencySymbol)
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
            Text(type == .creditCard
                ? "信用卡欠款填负数，例如 -1200。已用额度与待还款金额会按负债计算，不会增加总资产。"
                : "记录第一笔账单之前的余额。之后的所有收支会自动更新当前余额。")
        }
    }

    private var cardSection: some View {
        Section {
            if isBankCardStyle {
                Button {
                    showIssuerPicker = true
                } label: {
                    HStack(spacing: 12) {
                        Label("银行 / 机构", systemImage: "building.columns")
                            .font(FinFlowFont.body)
                            .foregroundStyle(FinFlowColor.ink)
                        Spacer(minLength: 8)
                        Text(issuerRowTitle)
                            .font(FinFlowFont.body)
                            .foregroundStyle(selectedIssuer == nil && trimmedCustomIssuer == nil
                                ? FinFlowColor.textSecondary
                                : FinFlowColor.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(FinFlowColor.textTertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("account.issuer")

                if issuerID == nil {
                    TextField("自定义机构名称（可选）", text: $customIssuerName)
                        .font(FinFlowFont.body)
                        .foregroundStyle(FinFlowColor.ink)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("account.customIssuer")
                }

                Picker("卡组织", selection: $network) {
                    Text("未设置").tag(CardNetwork.unknown)
                    ForEach(CardNetwork.selectable) { option in
                        Text(option.title).tag(option)
                    }
                }
                .accessibilityIdentifier("account.network")
            }

            Button {
                showThemePicker = true
            } label: {
                HStack(spacing: 12) {
                    Label("卡面主题", systemImage: "rectangle.on.rectangle")
                        .font(FinFlowFont.body)
                        .foregroundStyle(FinFlowColor.ink)
                    Spacer(minLength: 8)
                    Text(themeID.title)
                        .font(FinFlowFont.body)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(FinFlowColor.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("account.theme")

            Picker("账户币种", selection: $currencyCode) {
                ForEach(Self.currencyChoices) { option in
                    Text("\(option.name) \(option.code)").tag(option.code)
                }
            }
            .accessibilityIdentifier("account.currency")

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
            Text("卡片")
        } footer: {
            Text("卡组织仅在你手动选择后显示。只保存脱敏尾号，最多 4 位数字；不要填写完整卡号、有效期、CVV、PIN、网银或支付密码。银行、卡组织与电子钱包标志来自公开矢量资料，仅用于识别对应机构，商标归各自权利人所有。")
        }
    }

    private var issuerRowTitle: String {
        if let issuer = selectedIssuer {
            return issuer.localizedName
        }
        if let custom = trimmedCustomIssuer {
            return custom
        }
        return "选择银行或自定义机构"
    }

    private var aliasSection: some View {
        Section("别名（可选）") {
            TextField("例如：工资卡、日常小额支付", text: $note)
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.ink)
                .accessibilityIdentifier("account.note")
        }
    }

    private func connectionSection(_ account: Account) -> some View {
        Section {
            LabeledContent("服务", value: account.providerDisplayName == ManualAccountProvider.manualName ? "手动账户" : account.providerDisplayName)
            LabeledContent("状态", value: account.connectionStatus.title)
            if let synced = account.lastSyncedAt {
                LabeledContent("上次同步", value: FinFlowFormat.relativeDay(synced))
            }
        } header: {
            Text("连接状态")
        } footer: {
            Text("手动账户的余额来自本机账本。真实银行或钱包连接需要在服务端授权配置后才能使用，当前不会伪造连接。")
        }
    }

    private func errorSection(_ message: String) -> some View {
        Section {
            Label(message, systemImage: "exclamationmark.circle.fill")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.expense)
        }
    }

    private func applyIssuer(_ issuer: CardIssuer?) {
        issuerID = issuer?.id
        guard let issuer else { return }
        customIssuerName = ""
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            name = issuer.localizedName
        }
        if themeID != .custom, let preferred = CardThemeID(rawValue: issuer.defaultThemeID) {
            themeID = preferred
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
        if let existing = account {
            color = existing.type == type ? existing.colorHex : defaultColorHex(for: type)
        } else {
            color = defaultColorHex(for: type)
        }
        let networkRaw = network == .unknown ? nil : network.rawValue
        let resolvedIssuerID: String? = isBankCardStyle ? issuerID : nil

        if let account {
            account.name = trimmedName
            account.type = type
            account.initialBalance = balance
            account.icon = type.symbolName
            account.colorHex = color
            account.note = trimmedNote
            account.lastFourDigits = trimmedTail
            account.creditLimit = limit
            account.currencyCode = currencyCode
            account.cardIssuerID = resolvedIssuerID
            account.customIssuerName = resolvedIssuerID == nil && isBankCardStyle ? trimmedCustomIssuer : nil
            account.cardNetworkRaw = isBankCardStyle ? networkRaw : nil
            account.cardThemeID = themeID.rawValue
            account.cardArtworkData = artworkData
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
                currencyCode: currencyCode,
                connectionStatus: .manual,
                providerName: "Manual",
                lastSyncedAt: nil,
                lastBalance: nil,
                dataFreshness: .manual,
                creditLimit: limit,
                isHidden: false,
                isDefaultAccount: accounts.isEmpty,
                sortOrder: nextSortOrder,
                cardIssuerID: resolvedIssuerID,
                customIssuerName: resolvedIssuerID == nil && isBankCardStyle ? trimmedCustomIssuer : nil,
                cardNetworkRaw: isBankCardStyle ? networkRaw : nil,
                cardThemeID: themeID.rawValue,
                cardArtworkData: artworkData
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
