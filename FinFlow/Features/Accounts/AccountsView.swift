import SwiftData
import SwiftUI

struct AccountsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]

    @State private var editorTarget: AccountEditorTarget?
    @State private var pendingDelete: Account?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                        summary
                            .ffStaggeredAppear(0)

                        if accounts.isEmpty {
                            emptyState
                                .ffStaggeredAppear(1)
                        } else {
                            accountList
                        }
                    }
                    .padding(.horizontal, FinFlowLayout.pageHorizontal)
                    .padding(.top, FinFlowLayout.tightSpacing)
                    .padding(.bottom, FinFlowSpacing.xl)
                }
                .scrollIndicators(.hidden)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    addButton
                        .padding(.horizontal, FinFlowLayout.pageHorizontal)
                        .padding(.top, FinFlowLayout.tightSpacing)
                        .padding(.bottom, FinFlowLayout.navigationBottomGap)
                        .background(FinFlowColor.background)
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

        return FFTiltPanel(cornerRadius: FinFlowRadius.container) {
            VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                HStack(alignment: .firstTextBaseline) {
                    Text("总资产")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Spacer()
                    Text("\(accounts.count) 个账户")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textTertiary)
                }

                MoneyText(
                    amount: total,
                    sign: .none,
                    font: FinFlowFont.amountLarge,
                    color: FinFlowColor.ink
                )
                .accessibilityIdentifier("accounts.total")

                HStack(alignment: .top, spacing: 0) {
                    summaryMetric(label: "资产", amount: positive, tint: FinFlowColor.ink)
                    summaryDivider
                    summaryMetric(label: "负债", amount: negative, tint: negative < 0 ? FinFlowColor.expense : FinFlowColor.ink)
                }

                Text("总资产 = 各账户初始余额 + 全部收支 ± 账户转账")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(FinFlowLayout.pageHorizontal)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                FinFlowColor.surface,
                in: RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous)
                    .strokeBorder(FinFlowColor.hairline.opacity(0.8), lineWidth: 0.8)
            )
        }
        .accessibilityIdentifier("accounts.summary")
    }

    private func summaryMetric(label: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(label)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            MoneyText(amount: amount, sign: .none, font: FinFlowFont.label, color: tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summaryDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(width: 1, height: 30)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }

    // MARK: List

    private var accountList: some View {
        let balances = balanceMap

        return VStack(spacing: 0) {
            ForEach(accounts) { account in
                accountRow(account, balance: balances[account.id] ?? account.initialBalance)
                    .ffStaggeredAppear(1)

                if account.id != accounts.last?.id {
                    Rectangle()
                        .fill(FinFlowColor.hairline)
                        .frame(height: 0.8)
                        .padding(.leading, FinFlowLayout.rowIconSize + FinFlowLayout.groupSpacing)
                }
            }
        }
        .padding(.horizontal, 2)
    }

    private func accountRow(_ account: Account, balance: Decimal) -> some View {
        let tint = Color(hexString: account.colorHex)

        return HStack(spacing: FinFlowLayout.groupSpacing) {
            Button {
                FinFlowHaptics.selection()
                editorTarget = .edit(account)
            } label: {
                HStack(spacing: FinFlowLayout.groupSpacing) {
                    ZStack {
                        RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                            .fill(tint.opacity(0.12))
                        Image(systemName: account.icon)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(tint)
                    }
                    .frame(width: FinFlowLayout.rowIconSize, height: FinFlowLayout.rowIconSize)

                    VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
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
                        font: FinFlowFont.label,
                        color: balance < 0 ? FinFlowColor.expense : FinFlowColor.ink
                    )
                }
                .padding(.vertical, FinFlowLayout.groupSpacing)
                .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.99, pressedOpacity: 0.78))
            .accessibilityHint("编辑账户")
            .accessibilityIdentifier("accounts.row.\(account.name)")

            Menu {
                Button {
                    FinFlowHaptics.selection()
                    editorTarget = .edit(account)
                } label: {
                    Label("编辑账户", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    pendingDelete = account
                } label: {
                    Label("删除账户", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(FinFlowColor.textTertiary)
                    .frame(width: 34, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(account.name) 更多操作")
        }
    }

    private func accountSubtitle(_ account: Account) -> String {
        let trimmedNote = account.note.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedNote.isEmpty { return account.type.title }
        return "\(account.type.title) · \(trimmedNote)"
    }

    private var emptyState: some View {
        VStack(spacing: FinFlowLayout.groupSpacing) {
            Image(systemName: "wallet.pass")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(FinFlowColor.textTertiary)
            Text("还没有账户")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)
            Text("添加账户后，首页会显示总资产与各账户余额；不添加也可以继续按日常记账。")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, FinFlowSpacing.xl)
        .padding(.horizontal, FinFlowLayout.pageHorizontal)
    }

    private var addButton: some View {
        Button {
            FinFlowHaptics.selection()
            editorTarget = .new
        } label: {
            Label("新增账户", systemImage: "plus")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        .fill(FinFlowColor.brand)
                )
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let account: Account?

    @State private var name: String
    @State private var type: AccountType
    @State private var balanceText: String
    @State private var colorHex: String
    @State private var note: String
    @State private var errorMessage: String?

    private static let colorChoices = [
        "#172554", "#10B981", "#2563EB", "#F59E0B",
        "#EF4444", "#8B5CF6", "#EC4899", "#64748B"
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
            _colorHex = State(initialValue: "#172554")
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
            ScrollView {
                VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                    fieldBlock(title: "账户名称") {
                        TextField("例如：招行储蓄卡", text: $name)
                            .font(FinFlowFont.body)
                            .foregroundStyle(FinFlowColor.ink)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("account.name")
                    }

                    VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                        Text("账户类型")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                            .padding(.leading, 2)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: FinFlowLayout.tightSpacing) {
                                ForEach(AccountType.allCases) { option in
                                    let isSelected = type == option
                                    Button {
                                        guard type != option else { return }
                                        FinFlowHaptics.selection()
                                        withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                                            type = option
                                        }
                                    } label: {
                                        HStack(spacing: FinFlowLayout.microSpacing) {
                                            Image(systemName: option.symbolName)
                                                .font(.system(size: 11, weight: .semibold))
                                            Text(option.title)
                                                .font(FinFlowFont.caption)
                                                .fontWeight(isSelected ? .semibold : .medium)
                                        }
                                        .foregroundStyle(isSelected ? FinFlowColor.brandInk : FinFlowColor.textSecondary)
                                        .padding(.horizontal, FinFlowLayout.groupSpacing)
                                        .frame(height: 36)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(isSelected ? FinFlowColor.brand.opacity(0.13) : FinFlowColor.surface)
                                        )
                                        .overlay(
                                            Capsule(style: .continuous)
                                                .strokeBorder(
                                                    isSelected ? FinFlowColor.brand.opacity(0.32) : FinFlowColor.hairline.opacity(0.85),
                                                    lineWidth: 0.8
                                                )
                                        )
                                    }
                                    .buttonStyle(FFPressableStyle(pressedScale: 0.95))
                                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    fieldBlock(
                        title: "初始余额",
                        caption: type == .creditCard
                            ? "信用卡欠款可填负数，例如 -1200。"
                            : "记录第一笔账单之前的余额。"
                    ) {
                        HStack(spacing: FinFlowLayout.tightSpacing) {
                            Text("¥")
                                .font(FinFlowFont.label)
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
                    }

                    VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
                        Text("账户颜色")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                            .padding(.leading, 2)

                        HStack(spacing: FinFlowLayout.groupSpacing) {
                            ForEach(Self.colorChoices, id: \.self) { hex in
                                Button {
                                    colorHex = hex
                                    FinFlowHaptics.selection()
                                } label: {
                                    Circle()
                                        .fill(Color(hexString: hex))
                                        .frame(width: 32, height: 32)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(FinFlowColor.surface, lineWidth: colorHex == hex ? 3 : 0)
                                        )
                                        .frame(height: 42)
                                }
                                .buttonStyle(FFPressableStyle(pressedScale: 0.90))
                                .accessibilityLabel("颜色 \(hex)")
                                .accessibilityAddTraits(colorHex == hex ? .isSelected : [])
                            }
                        }
                    }

                    fieldBlock(title: "备注（可选）") {
                        TextField("例如：工资卡、日常小额支付", text: $note)
                            .font(FinFlowFont.body)
                            .foregroundStyle(FinFlowColor.ink)
                            .accessibilityIdentifier("account.note")
                    }

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowSpacing.md)
                .padding(.bottom, FinFlowSpacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(FinFlowColor.background.ignoresSafeArea())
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
            .presentationCornerRadius(32)
            .presentationBackground(FinFlowColor.background)
        }
    }

    private func fieldBlock<Content: View>(
        title: String,
        caption: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            Text(title)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .padding(.leading, 2)

            VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                content()
                if let caption {
                    Text(caption)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textTertiary)
                }
            }
            .padding(FinFlowLayout.groupSpacing)
            .frame(maxWidth: .infinity, alignment: .leading)
            .ffInputCard()
        }
    }

    private static func sanitiseSignedAmount(_ input: String) -> String {
        let isNegative = input.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("-")
        let digits = isNegative ? String(input.trimmingCharacters(in: .whitespacesAndNewlines).dropFirst()) : input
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
