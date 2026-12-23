import SwiftData
import SwiftUI

struct AccountsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]

    @State private var editorTarget: AccountEditorTarget?
    @State private var pendingDelete: Account?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowColor.groupedBackground.ignoresSafeArea()

                List {
                    Section {
                        summary
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }

                    if accounts.isEmpty {
                        Section {
                            emptyState
                                .listRowBackground(Color.clear)
                        }
                    } else {
                        Section("账户") {
                            ForEach(accounts) { account in
                                accountRow(account, balance: balanceMap[account.id] ?? account.initialBalance)
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button(role: .destructive) {
                                            pendingDelete = account
                                        } label: {
                                            Label("删除", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    addButton
                        .padding(.horizontal, FinFlowLayout.pageHorizontal)
                        .padding(.top, FinFlowLayout.tightSpacing)
                        .padding(.bottom, FinFlowLayout.navigationBottomGap)
                        .background(FinFlowColor.groupedBackground)
                }
            }
            .navigationTitle("账户管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(item: $editorTarget) { target in
                AccountEditorSheet(account: target.account)
            }
            .confirmationDialog(
                "删除这个账户？",
                isPresented: Binding(
                    get: { pendingDelete != nil },
                    set: { if !$0 { pendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let account = pendingDelete {
                    Button("删除“\(account.name)”", role: .destructive) {
                        deleteAccount(account)
                    }
                }
                Button("取消", role: .cancel) { pendingDelete = nil }
            } message: {
                Text("关联的账单会保留为“日常记账”，涉及该账户的转账会被删除。此操作无法撤销。")
            }
            .alert("操作失败", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    // MARK: Summary

    private var summary: some View {
        let balances = balanceMap
        let total = accounts.reduce(Decimal.zero) { $0 + (balances[$1.id] ?? $1.initialBalance) }
        let positive = accounts.reduce(Decimal.zero) { partial, account in
            let value = balances[account.id] ?? account.initialBalance
            return value > 0 ? partial + value : partial
        }
        let negative = accounts.reduce(Decimal.zero) { partial, account in
            let value = balances[account.id] ?? account.initialBalance
            return value < 0 ? partial + value : partial
        }

        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(alignment: .firstTextBaseline) {
                Text("总资产")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Spacer()
                Text("\(accounts.count) 个账户")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            MoneyText(
                amount: total,
                sign: .none,
                font: FinFlowFont.amountHero,
                color: FinFlowColor.ink
            )
            .accessibilityIdentifier("accounts.total")

            FinFlowDivider()

            HStack(alignment: .top, spacing: 0) {
                summaryMetric(label: "资产", amount: positive, tint: FinFlowColor.ink)
                summaryDivider
                summaryMetric(label: "负债", amount: negative, tint: negative < 0 ? FinFlowColor.expense : FinFlowColor.ink)
            }

            Text("总资产 = 各账户初始余额 + 全部收支 ± 账户转账")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, FinFlowLayout.tightSpacing)
        .accessibilityIdentifier("accounts.summary")
    }

    private func summaryMetric(label: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(label)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            MoneyText(amount: amount, sign: .none, font: FinFlowFont.strong, color: tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summaryDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(width: 0.5, height: 30)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }

    // MARK: Rows

    private func accountRow(_ account: Account, balance: Decimal) -> some View {
        Button {
            FinFlowHaptics.selection()
            editorTarget = .edit(account)
        } label: {
            HStack(spacing: FinFlowLayout.groupSpacing) {
                Image(systemName: account.icon)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(account.name)
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                        .lineLimit(1)
                    Text(accountSubtitle(account))
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: FinFlowLayout.tightSpacing)

                MoneyText(
                    amount: balance,
                    sign: .none,
                    font: FinFlowFont.strong,
                    color: balance < 0 ? FinFlowColor.expense : FinFlowColor.ink
                )
                .multilineTextAlignment(.trailing)
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("编辑账户")
        .accessibilityIdentifier("accounts.row.\(account.name)")
    }

    private func accountSubtitle(_ account: Account) -> String {
        let trimmedNote = account.note.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedNote.isEmpty { return account.type.title }
        return "\(account.type.title) · \(trimmedNote)"
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            Text("还没有账户")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
            Text("添加账户后，首页会显示总资产与各账户余额；不添加也可以继续按日常记账。")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, FinFlowLayout.groupSpacing)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var addButton: some View {
        Button {
            FinFlowHaptics.selection()
            editorTarget = .new
        } label: {
            Label("新增账户", systemImage: "plus")
                .font(FinFlowFont.strong)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(FinFlowColor.brand)
        .accessibilityIdentifier("accounts.add")
    }

    // MARK: Data and actions

    private var balanceMap: [UUID: Decimal] {
        FinanceCalculator.balances(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
    }

    private func deleteAccount(_ account: Account) {
        let accountID = account.id

        // Detach everyday transactions first so the cascade rule on
        // Account.transactions does not delete the user's ledger history.
        for transaction in transactions where transaction.account?.id == accountID {
            transaction.account = nil
        }
        for transfer in transfers
        where transfer.fromAccount?.id == accountID || transfer.toAccount?.id == accountID {
            modelContext.delete(transfer)
        }

        do {
            try modelContext.save()
            modelContext.delete(account)
            try modelContext.save()
            FinFlowHaptics.success()
            pendingDelete = nil
        } catch {
            modelContext.rollback()
            errorMessage = "删除账户失败，请稍后重试。"
        }
    }
}

private struct AccountEditorTarget: Identifiable {
    let account: Account?

    var id: String {
        account?.id.uuidString ?? "new"
    }

    static let new = AccountEditorTarget(account: nil)

    static func edit(_ account: Account) -> AccountEditorTarget {
        AccountEditorTarget(account: account)
    }
}

private struct AccountEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let account: Account?

    @State private var name: String
    @State private var type: AccountType
    @State private var balanceText: String
    @State private var colorHex: String
    @State private var note: String
    @State private var errorMessage: String?

    private static let colorChoices = [
        "#1F6F60", "#2C755B", "#3F7DA6", "#B0803A",
        "#A65555", "#6B6FA3", "#9A6F86", "#6F7680"
    ]

    init(account: Account?) {
        self.account = account
        if let account {
            _name = State(initialValue: account.name)
            _type = State(initialValue: account.type)
            _balanceText = State(initialValue: Self.editableAmountText(account.initialBalance))
            _colorHex = State(initialValue: account.colorHex)
            _note = State(initialValue: account.note)
        } else {
            _name = State(initialValue: "")
            _type = State(initialValue: .debitCard)
            _balanceText = State(initialValue: "0")
            _colorHex = State(initialValue: "#1F6F60")
            _note = State(initialValue: "")
        }
    }

    private var isEditing: Bool {
        account != nil
    }

    private var parsedBalance: Decimal? {
        let trimmed = balanceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "-" { return 0 }
        return FinFlowFormat.parseAmount(trimmed)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedBalance != nil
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
        NavigationStack {
            Form {
                Section("账户名称") {
                    TextField("例如：招行储蓄卡", text: $name)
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
                } header: {
                    Text("初始余额")
                } footer: {
                    Text(type == .creditCard
                        ? "信用卡欠款可填负数，例如 -1200。"
                        : "记录第一笔账单之前的余额。")
                }

                Section("账户颜色") {
                    HStack(spacing: FinFlowLayout.groupSpacing) {
                        ForEach(Self.colorChoices, id: \.self) { hex in
                            Button {
                                colorHex = hex
                                FinFlowHaptics.selection()
                            } label: {
                                Circle()
                                    .fill(Color(hexString: hex))
                                    .frame(width: 26, height: 26)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(FinFlowColor.ink, lineWidth: colorHex == hex ? 2 : 0)
                                            .padding(-4)
                                    )
                                    .frame(width: 34, height: 34)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("颜色 \(hex)")
                            .accessibilityAddTraits(colorHex == hex ? .isSelected : [])
                        }
                    }
                }

                Section("备注（可选）") {
                    TextField("例如：工资卡、日常小额支付", text: $note)
                        .font(FinFlowFont.body)
                        .foregroundStyle(FinFlowColor.ink)
                        .accessibilityIdentifier("account.note")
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
            .navigationTitle(isEditing ? "编辑账户" : "新增账户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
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

    private static func sanitiseSignedAmount(_ input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let isNegative = trimmed.hasPrefix("-")
        let digits = isNegative ? String(trimmed.dropFirst()) : input
        let sanitised = FinFlowFormat.sanitizeAmountInput(digits)
        guard isNegative else { return sanitised }
        return "-" + sanitised
    }

    private func save() {
        guard canSave, let balance = parsedBalance else { return }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        if let account {
            account.name = trimmedName
            account.type = type
            account.initialBalance = balance
            account.icon = type.symbolName
            account.colorHex = colorHex
            account.note = trimmedNote
        } else {
            let newAccount = Account(
                name: trimmedName,
                type: type,
                initialBalance: balance,
                icon: type.symbolName,
                colorHex: colorHex,
                note: trimmedNote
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
