import Charts
import SwiftData
import SwiftUI

struct AccountDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let account: Account

    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Transfer.date, order: .reverse) private var transfers: [Transfer]

    @AppStorage("finflow.hideAmounts") private var hideAmounts = false
    @State private var now = Date()
    @State private var showEditor = false
    @State private var showConnection = false
    @State private var showAutoRecord = false
    @State private var showCalibration = false
    @State private var selectedEntry: LedgerEntry?
    @State private var pendingDelete = false
    @State private var message: String?
    @State private var isSyncing = false

    private var balance: Decimal {
        FinanceCalculator.balances(
            accounts: [account],
            transactions: transactions,
            transfers: transfers
        )[account.id] ?? account.initialBalance
    }

    private var summary: PeriodSummary {
        FinanceCalculator.accountSummary(transactions: transactions, accountID: account.id)
    }

    private var entries: [LedgerEntry] {
        let accountTransactions = transactions
            .filter { $0.account?.id == account.id }
            .map(LedgerEntry.transaction)
        let accountTransfers = transfers
            .filter { $0.fromAccount?.id == account.id || $0.toAccount?.id == account.id }
            .map(LedgerEntry.transfer)
        return (accountTransactions + accountTransfers).sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date > rhs.date }
            return lhs.createdAt > rhs.createdAt
        }
    }

    private var trend: [AccountBalancePoint] {
        FinanceCalculator.accountBalanceTrend(
            account: account,
            transactions: transactions,
            transfers: transfers,
            days: 30,
            endingAt: now,
            calendar: .current
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                BankCardView(
                    presentation: BankCardPresentation(
                        account: account,
                        balance: balance,
                        isDefault: account.isDefaultAccount == true
                    )
                )

                connectionRow
                automationSection

                if account.isCreditCard {
                    creditSection
                }

                flowSection
                trendSection
                recentTransactionsSection
            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .padding(.top, FinFlowLayout.tightSpacing)
            .padding(.bottom, FinFlowLayout.moduleSpacing * 2)
        }
        .scrollIndicators(.hidden)
        .background(FinFlowColor.background.ignoresSafeArea())
        .navigationTitle(account.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showEditor = true
                    } label: {
                        Label("编辑账户", systemImage: "pencil")
                    }
                    Button {
                        sync()
                    } label: {
                        Label("立即同步", systemImage: "arrow.clockwise")
                    }
                    Button {
                        showConnection = true
                    } label: {
                        Label("连接状态", systemImage: "link")
                    }
                    Divider()
                    Button(role: .destructive) {
                        pendingDelete = true
                    } label: {
                        Label("删除账户", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(FinFlowColor.ink)
                }
                .accessibilityLabel("账户操作")
                .accessibilityIdentifier("accountDetail.menu")
            }
        }
        .sheet(isPresented: $showEditor) {
            AccountEditorSheet(target: .edit(account))
        }
        .sheet(isPresented: $showConnection) {
            AccountConnectionView(account: account)
        }
        .sheet(isPresented: $showAutoRecord) {
            AutoRecordSettingsView()
        }
        .sheet(isPresented: $showCalibration) {
            BalanceCalibrationView(accountID: account.id)
        }
        .sheet(item: $selectedEntry) { entry in
            EntryDetailSheet(entry: entry)
        }
        .confirmationDialog(
            "删除“\(account.name)”？",
            isPresented: $pendingDelete,
            titleVisibility: .visible
        ) {
            Button("删除账户", role: .destructive) {
                deleteAccount()
            }
            Button("取消", role: .cancel) {}
        }
        .alert("提示", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
        .environment(\.finFlowHideAmounts, hideAmounts)
        .onAppear {
            now = .now
        }
    }

    // MARK: Connection

    private var connectionRow: some View {
        Button {
            showConnection = true
        } label: {
            HStack(spacing: FinFlowLayout.groupSpacing) {
                Image(systemName: account.connectionStatus.symbolName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(account.connectionStatus.isConnected ? FinFlowColor.income : FinFlowColor.textSecondary)
                    .frame(width: 22)

                Text(LocalizedStringKey(account.connectionStatus.title))
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)

                Spacer(minLength: FinFlowLayout.tightSpacing)

                if isSyncing {
                    ProgressView()
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(FinFlowColor.textTertiary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("accountDetail.connection")
    }

    private var syncDetail: String {
        let provider = account.providerDisplayName
        if let last = account.lastSyncedAt {
            return "\(provider) · 更新于\(FinFlowFormat.relativeDay(last, now: now))"
        }
        return "\(provider) · 尚未同步"
    }

    // MARK: Automation & calibration

    private var automationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("数据来源与校准")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)

            VStack(spacing: 8) {
                LabeledContent("数据来源", value: account.dataSource.title)
                LabeledContent(
                    "上次同步",
                    value: account.lastSyncedAt.map { FinFlowFormat.longDate($0) } ?? "尚未同步"
                )
                LabeledContent(
                    "余额校准",
                    value: account.lastCalibratedAt.map { FinFlowFormat.longDate($0) } ?? "未校准"
                )
            }
            .font(FinFlowFont.caption)
            .foregroundStyle(FinFlowColor.textSecondary)

            HStack(spacing: 10) {
                Button {
                    showAutoRecord = true
                } label: {
                    Label("导入新账单 / 自动记录", systemImage: "doc.text")
                        .font(FinFlowFont.caption.weight(.semibold))
                        .foregroundStyle(FinFlowColor.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                .fill(FinFlowColor.surfaceMuted)
                        )
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                .accessibilityIdentifier("accountDetail.automation")

                Button {
                    showCalibration = true
                } label: {
                    Label("校准余额", systemImage: "scalemass")
                        .font(FinFlowFont.caption.weight(.semibold))
                        .foregroundStyle(FinFlowColor.brandInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                .fill(FinFlowColor.brandInk.opacity(0.10))
                        )
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                .accessibilityIdentifier("accountDetail.calibrate")
            }
        }
        .padding(16)
        .ffInputCard()
    }

    // MARK: Credit card

    private var creditSection: some View {
        let credit = FinanceCalculator.creditCardSnapshot(balance: balance, limit: account.creditLimit)
        return VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            sectionTitle("信用额度", detail: account.creditLimit == nil ? "未设置" : nil)

            if let limit = credit.limit {
                HStack(alignment: .top, spacing: 0) {
                    metric(title: "信用额度", amount: limit, tint: FinFlowColor.ink)
                    metricDivider
                    metric(title: "已用额度", amount: credit.used, tint: credit.used > 0 ? FinFlowColor.expense : FinFlowColor.ink)
                    metricDivider
                    metric(title: "可用额度", amount: credit.available ?? 0, tint: FinFlowColor.income)
                }

                if let utilization = credit.utilization {
                    FFProgressBar(
                        progress: min(max(utilization, 0), 1),
                        tint: utilization >= 0.8 ? FinFlowColor.warning : FinFlowColor.brandInk,
                        height: 6
                    )
                }

                HStack(alignment: .firstTextBaseline) {
                    Text("待还款金额")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                    Spacer()
                    MoneyText(
                        amount: credit.due,
                        sign: .none,
                        font: FinFlowFont.strong,
                        color: credit.due > 0 ? FinFlowColor.expense : FinFlowColor.ink
                    )
                }
                .padding(.top, FinFlowLayout.microSpacing)
            } else {
                VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("已用额度")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                        Spacer()
                        MoneyText(
                            amount: credit.used,
                            sign: .none,
                            font: FinFlowFont.strong,
                            color: credit.used > 0 ? FinFlowColor.expense : FinFlowColor.ink
                        )
                    }
                    Button("设置信用额度") {
                        showEditor = true
                    }
                    .buttonStyle(.bordered)
                    .tint(FinFlowColor.ink)
                    .accessibilityIdentifier("accountDetail.setCreditLimit")
                }
            }
        }
        .accessibilityIdentifier("accountDetail.credit")
    }

    // MARK: Flow metrics

    private var flowSection: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            sectionTitle("累计流水", detail: "全部已记录账单")
            HStack(alignment: .top, spacing: 0) {
                metric(title: "收入总额", amount: summary.income, tint: FinFlowColor.income)
                metricDivider
                metric(title: "支出总额", amount: summary.expense, tint: FinFlowColor.expense)
                metricDivider
                metric(title: "净流入", amount: summary.net, tint: summary.net >= 0 ? FinFlowColor.ink : FinFlowColor.expense)
            }
        }
    }

    // MARK: Balance trend

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            sectionTitle("余额变化", detail: "近 30 天")
            Chart(trend) { point in
                AreaMark(
                    x: .value("日期", point.date),
                    y: .value("余额", NSDecimalNumber(decimal: point.balance).doubleValue)
                )
                .foregroundStyle(
                    LinearGradient(
                        colors: [FinFlowColor.chartPrimary.opacity(0.22), FinFlowColor.chartPrimary.opacity(0.01)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .interpolationMethod(.monotone)

                LineMark(
                    x: .value("日期", point.date),
                    y: .value("余额", NSDecimalNumber(decimal: point.balance).doubleValue)
                )
                .foregroundStyle(FinFlowColor.chartPrimary)
                .lineStyle(StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .interpolationMethod(.monotone)
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine()
                        .foregroundStyle(FinFlowColor.hairline)
                    AxisValueLabel {
                        if let date = value.as(Date.self) {
                            Text(date, format: .dateTime.month(.defaultDigits).day())
                                .font(FinFlowFont.micro)
                                .foregroundStyle(FinFlowColor.textTertiary)
                        }
                    }
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 150)
            .accessibilityLabel("近 30 天账户余额变化图")
        }
    }

    // MARK: Recent transactions

    private var recentTransactionsSection: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            sectionTitle("最近交易", detail: L10n.format("%lld 笔", entries.count))
            if entries.isEmpty {
                Text("这个账户还没有账单或转账记录。")
                    .font(FinFlowFont.body)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .padding(.vertical, FinFlowLayout.groupSpacing)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(entries.prefix(8))) { entry in
                        Button {
                            selectedEntry = entry
                        } label: {
                            LedgerRow(entry: entry, now: now)
                                .padding(.vertical, FinFlowLayout.groupSpacing)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("accountDetail.entry")
                        if entry.id != entries.prefix(8).last?.id {
                            FinFlowDivider()
                        }
                    }
                }
            }
        }
    }

    // MARK: Shared pieces

    private func sectionTitle(_ title: String, detail: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(LocalizedStringKey(title))
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.ink)
            Spacer(minLength: FinFlowLayout.tightSpacing)
            if let detail {
                Text(LocalizedStringKey(detail))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            }
        }
    }

    private func metric(title: String, amount: Decimal, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
            Text(LocalizedStringKey(title))
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            MoneyText(amount: amount, sign: .none, font: FinFlowFont.strong, color: tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(width: 0.5, height: 34)
            .padding(.horizontal, FinFlowLayout.groupSpacing)
    }

    // MARK: Actions

    private func sync() {
        guard !isSyncing else { return }
        isSyncing = true
        let currentBalance = balance
        Task { @MainActor in
            let outcome = await AccountBalanceSyncService.sync(
                account: account,
                derivedBalance: currentBalance,
                context: modelContext
            )
            isSyncing = false
            message = outcome.message
        }
    }

    private func deleteAccount() {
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
            dismiss()
        } catch {
            modelContext.rollback()
            message = "删除账户失败，请稍后重试。"
        }
    }
}
