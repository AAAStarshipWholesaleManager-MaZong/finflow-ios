import SwiftData
import SwiftUI
import UniformTypeIdentifiers

enum WalletSection: String, CaseIterable, Identifiable {
    case bankCards
    case digitalWallets
    case cash
    case investment
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bankCards: "银行卡"
        case .digitalWallets: "数字钱包"
        case .cash: "现金"
        case .investment: "投资"
        case .other: "其他"
        }
    }

    static func section(for type: AccountType) -> WalletSection {
        switch type {
        case .debitCard, .bankCard, .creditCard: .bankCards
        case .alipay, .wechat, .paypal: .digitalWallets
        case .cash: .cash
        case .investment: .investment
        case .custom: .other
        }
    }
}

struct WalletView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    @AppStorage("finflow.hideAmounts") private var hideAmounts = false

    @State private var navigationPath: [UUID] = []
    @State private var editorTarget: AccountEditorTarget?
    @State private var pendingDelete: Account?
    @State private var connectionAccount: Account?
    @State private var showConnections = false
    @State private var showHiddenAccounts = false
    @State private var syncMessage: String?
    @State private var now = Date()

    private var calendar: Calendar { .current }
    private var reportCurrency: String {
        let value = profiles.first?.currencyCode.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? "CNY" : value.uppercased()
    }

    private var balanceMap: [UUID: Decimal] {
        FinanceCalculator.balances(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
    }

    private var reportAccounts: [Account] {
        accounts.filter { $0.displayCurrencyCode == reportCurrency }
    }

    private var otherCurrencyAccounts: [Account] {
        accounts.filter { $0.displayCurrencyCode != reportCurrency }
    }

    private var hiddenAccounts: [Account] {
        ordered(accounts.filter { $0.isHidden == true })
    }

    private var visibleAccounts: [Account] {
        showHiddenAccounts ? accounts : accounts.filter { $0.isHidden != true }
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                FinFlowColor.background.ignoresSafeArea()
                walletList
            }
            .navigationTitle("钱包")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("wallet.done")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        FinFlowHaptics.selection()
                        editorTarget = .new
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(FinFlowColor.ink)
                    }
                    .accessibilityLabel("新增账户")
                    .accessibilityIdentifier("wallet.add")
                }
            }
            .navigationDestination(for: UUID.self) { id in
                if let account = accounts.first(where: { $0.id == id }) {
                    AccountDetailView(account: account)
                } else {
                    ContentUnavailableView("账户不存在", systemImage: "wallet.pass")
                }
            }
            .sheet(item: $editorTarget) { target in
                AccountEditorSheet(target: target)
            }
            .sheet(item: $connectionAccount) { account in
                AccountConnectionView(account: account)
            }
            .sheet(isPresented: $showConnections) {
                FinancialConnectionsView()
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
            .alert("提示", isPresented: Binding(
                get: { syncMessage != nil },
                set: { if !$0 { syncMessage = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(syncMessage ?? "")
            }
            .environment(\.finFlowHideAmounts, hideAmounts)
        }
        .onAppear {
            now = .now
        }
        .onChange(of: accounts.count) { _, _ in
            if !accounts.contains(where: { $0.isDefaultAccount == true }),
               let first = ordered(accounts).first {
                first.isDefaultAccount = true
                try? modelContext.save()
            }
        }
        .task {
            #if DEBUG
            if let name = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_OPEN_ACCOUNT"],
               let account = accounts.first(where: { $0.name == name }) {
                try? await Task.sleep(nanoseconds: 350_000_000)
                navigationPath.append(account.id)
            }
            #endif
        }
    }

    // MARK: List

    private var walletList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                summary
                    .ffCard(radius: FinFlowRadius.card, padding: FinFlowSpacing.lg)
                    .padding(.top, FinFlowLayout.tightSpacing)

                if !visibleAccounts.isEmpty {
                    ForEach(WalletSection.allCases) { section in
                        let accountsInSection = accounts(for: section)
                        if !accountsInSection.isEmpty {
                            walletSection(section, accounts: accountsInSection)
                        }
                    }
                } else {
                    emptyState
                }

                if !hiddenAccounts.isEmpty {
                    hiddenAccountsControl
                }

                connectionsFooter
            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .padding(.bottom, FinFlowLayout.moduleSpacing * 2)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Summary

    private var summary: some View {
        let overview = FinanceCalculator.balanceOverview(
            accounts: reportAccounts,
            transactions: transactions,
            transfers: transfers
        )
        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            Text("账户总览")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)

            HStack(alignment: .firstTextBaseline) {
                Text("总资产")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Spacer()
                Text("报表币种 \(reportCurrency)")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }

            MoneyText(
                amount: overview.total,
                sign: .none,
                font: FinFlowFont.amountHero,
                color: FinFlowColor.ink
            )
            .accessibilityIdentifier("wallet.total")

            HStack(alignment: .top, spacing: FinFlowLayout.moduleSpacing) {
                summaryMetric(title: "资产", amount: overview.assets, tint: FinFlowColor.ink)
                summaryMetric(
                    title: "负债",
                    amount: overview.liabilities,
                    tint: overview.liabilities > 0 ? FinFlowColor.expense : FinFlowColor.ink
                )
                Spacer(minLength: 0)
                Button {
                    FinFlowHaptics.selection()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        hideAmounts.toggle()
                    }
                } label: {
                    Label(hideAmounts ? "显示余额" : "隐藏余额", systemImage: hideAmounts ? "eye" : "eye.slash")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(minHeight: 36)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("wallet.hideBalances")
            }

            HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.groupSpacing) {
                Text("\(reportAccounts.count) 个账户")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                Spacer()
                if !otherCurrencyAccounts.isEmpty {
                    Text("另有 \(otherCurrencyAccounts.count) 个其他币种账户未计入")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textTertiary)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wallet.summary")
    }

    private func summaryMetric(title: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            MoneyText(amount: amount, sign: .none, font: FinFlowFont.strong, color: tint)
        }
    }

    // MARK: Sections

    private func accounts(for section: WalletSection) -> [Account] {
        ordered(visibleAccounts.filter { WalletSection.section(for: $0.type) == section })
    }

    private func walletSection(_ section: WalletSection, accounts: [Account]) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            Text(section.title)
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)

            WalletCardStack(
                accounts: accounts,
                spacing: FinFlowLayout.groupSpacing + 2,
                onCommit: { reordered in
                    commitOrder(reordered)
                }
            ) { account in
                let sectionAccounts = self.accounts(for: section)
                let index = sectionAccounts.firstIndex(where: { $0.id == account.id }) ?? 0
                WalletAccountCard(
                    account: account,
                    balance: balanceMap[account.id] ?? account.initialBalance,
                    isDefault: account.isDefaultAccount == true,
                    now: now,
                    canMoveUp: index > 0,
                    canMoveDown: index < sectionAccounts.count - 1,
                    onTap: { navigationPath.append(account.id) },
                    onEdit: { editorTarget = .edit(account) },
                    onSync: { sync(account) },
                    onToggleHidden: {
                        account.isHidden = !(account.isHidden ?? false)
                        try? modelContext.save()
                    },
                    onSetDefault: { setDefault(account) },
                    onConnection: { connectionAccount = account },
                    onTransactions: { navigationPath.append(account.id) },
                    onDelete: { pendingDelete = account },
                    onMoveUp: { move(account, by: -1) },
                    onMoveDown: { move(account, by: 1) }
                )
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            Text("还没有账户")
                .font(FinFlowFont.title)
                .foregroundStyle(FinFlowColor.ink)
            Text("添加银行卡、支付宝、微信支付或现金账户，开始查看你的完整财务全貌。")
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, FinFlowLayout.moduleSpacing)
    }

    private var hiddenAccountsControl: some View {
        Button {
            FinFlowHaptics.selection()
            withAnimation(.easeInOut(duration: 0.2)) {
                showHiddenAccounts.toggle()
            }
        } label: {
            HStack {
                Label(
                    showHiddenAccounts ? "隐藏已隐藏账户" : "显示 \(hiddenAccounts.count) 个隐藏账户",
                    systemImage: showHiddenAccounts ? "eye.slash" : "eye"
                )
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("wallet.hiddenAccounts")
    }

    private var connectionsFooter: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            FinFlowDivider()
            Button {
                FinFlowHaptics.selection()
                showConnections = true
            } label: {
                HStack(spacing: FinFlowLayout.groupSpacing) {
                    Image(systemName: "link")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("金融连接")
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.ink)
                        Text("手动账户可用 · 真实银行连接尚未配置")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(FinFlowColor.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("wallet.connections")

            Text("账户信息仅用于展示与本地账本计算；不会保存完整卡号、CVV 或支付密码。")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, FinFlowLayout.tightSpacing)
    }

    // MARK: Ordering and actions

    /// Persists the visual order produced by long-press drag sorting. Called as
    /// the dragged card snaps past a neighbour, so the order is already durable
    /// if the drag session ends outside a drop target.
    private func commitOrder(_ reordered: [Account]) {
        for (index, account) in reordered.enumerated() {
            account.sortOrder = index
        }
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            syncMessage = "调整顺序失败，请稍后重试"
        }
    }

    private func ordered(_ source: [Account]) -> [Account] {
        source.sorted { lhs, rhs in
            let left = lhs.sortOrder ?? 0
            let right = rhs.sortOrder ?? 0
            if left != right { return left < right }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
            return lhs.name < rhs.name
        }
    }

    private func setDefault(_ account: Account) {
        for item in accounts {
            item.isDefaultAccount = (item.id == account.id)
        }
        do {
            try modelContext.save()
            FinFlowHaptics.success()
        } catch {
            modelContext.rollback()
            syncMessage = "保存默认账户失败，请稍后重试"
        }
    }

    private func move(_ account: Account, by offset: Int) {
        guard let section = WalletSection.allCases.first(where: {
            WalletSection.section(for: account.type) == $0
        }) else { return }
        var sectionAccounts = accounts(for: section)
        guard let index = sectionAccounts.firstIndex(where: { $0.id == account.id }) else { return }
        let targetIndex = index + offset
        guard sectionAccounts.indices.contains(targetIndex) else { return }
        sectionAccounts.swapAt(index, targetIndex)
        for (position, item) in sectionAccounts.enumerated() {
            item.sortOrder = position
        }
        do {
            try modelContext.save()
            FinFlowHaptics.selection()
        } catch {
            modelContext.rollback()
            syncMessage = "调整顺序失败，请稍后重试"
        }
    }

    private func sync(_ account: Account) {
        let derived = balanceMap[account.id] ?? account.initialBalance
        Task { @MainActor in
            let outcome = await AccountBalanceSyncService.sync(
                account: account,
                derivedBalance: derived,
                context: modelContext
            )
            syncMessage = outcome.message
        }
    }

    private func deleteAccount(_ account: Account) {
        let accountID = account.id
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
            syncMessage = "删除账户失败，请稍后重试"
        }
    }
}

// MARK: - Magnetic drag sorting

/// Vertical stack that lets cards be reordered with a long-press drag while
/// keeping normal ScrollView scrolling intact. Crossing a neighbouring card
/// reorders immediately with an elastic spring (the "magnetic" snap) and
/// persists the new sort order; the system lift preview provides the slight
/// scale-up while dragging.
private struct WalletCardStack<Card: View>: View {
    let accounts: [Account]
    let spacing: CGFloat
    let onCommit: ([Account]) -> Void
    let card: (Account) -> Card

    @State private var ordered: [Account] = []
    @State private var draggingID: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        accounts: [Account],
        spacing: CGFloat,
        onCommit: @escaping ([Account]) -> Void,
        @ViewBuilder card: @escaping (Account) -> Card
    ) {
        self.accounts = accounts
        self.spacing = spacing
        self.onCommit = onCommit
        self.card = card
    }

    var body: some View {
        VStack(spacing: spacing) {
            ForEach(ordered) { account in
                card(account)
                    .onDrag {
                        draggingID = account.id
                        FinFlowHaptics.light()
                        return NSItemProvider(object: account.id.uuidString as NSString)
                    } preview: {
                        card(account)
                            .scaleEffect(1.02)
                    }
                    .onDrop(
                        of: [UTType.text.identifier],
                        delegate: WalletCardDropDelegate(
                            item: account,
                            ordered: $ordered,
                            draggingID: $draggingID,
                            reduceMotion: reduceMotion,
                            onCommit: { onCommit(ordered) }
                        )
                    )
            }
        }
        .onAppear {
            if ordered.isEmpty {
                ordered = accounts
            }
        }
        .onChange(of: accounts.map(\.id)) { _, _ in
            ordered = accounts
        }
    }
}

private struct WalletCardDropDelegate: DropDelegate {
    let item: Account
    @Binding var ordered: [Account]
    @Binding var draggingID: UUID?
    let reduceMotion: Bool
    let onCommit: () -> Void

    func dropEntered(info: DropInfo) {
        guard let draggingID,
              draggingID != item.id,
              let from = ordered.firstIndex(where: { $0.id == draggingID }),
              let to = ordered.firstIndex(where: { $0.id == item.id }) else {
            return
        }
        withAnimation(reduceMotion ? nil : FinFlowMotion.elasticSpring) {
            ordered.move(
                fromOffsets: IndexSet(integer: from),
                toOffset: to > from ? to + 1 : to
            )
        }
        FinFlowHaptics.selection()
        onCommit()
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingID = nil
        onCommit()
        return true
    }
}