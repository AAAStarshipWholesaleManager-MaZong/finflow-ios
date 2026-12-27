import SwiftData
import SwiftUI
import UniformTypeIdentifiers

private enum AutoRecordSheet: Identifiable {
    case initializeAccount
    case mappings
    case pending
    case calibrate(UUID)
    case guide

    var id: String {
        switch self {
        case .initializeAccount: "init"
        case .mappings: "mappings"
        case .pending: "pending"
        case .calibrate(let id): "calibrate-\(id.uuidString)"
        case .guide: "guide"
        }
    }
}

/// Automation hub. It never claims to sync another app automatically: each
/// entry states the exact user action (initialize baseline, import official
/// bill, bank SMS automation, screenshot recording, calibrate balance).
struct AutoRecordSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @Query(sort: \PendingItem.createdAt, order: .reverse) private var pendingItems: [PendingItem]

    @AppStorage(FinFlowAutoRecordService.enabledKey) private var autoRecordEnabled = true
    @AppStorage("finflow.autoRecord.screenshotEnabled") private var screenshotEnabled = true
    @State private var messageText = ""
    @State private var resultMessage: String?
    @State private var resultIsSuccess = false
    @State private var errorMessage: String?
    @State private var activeSheet: AutoRecordSheet?
    @State private var showImporter = false
    @State private var pendingImportSource: FinFlowImportSource = .wechatBill
    @State private var billPreview: BillImportPreview?
    @State private var importError: String?

    private var pendingCount: Int {
        pendingItems.filter { $0.status == .pending }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    toggleCard
                    accountBaselineCard
                    importCard
                    textRecordCard
                    toolsCard
                    dataBoundaryNote
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.groupSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("消费自动记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("autoRecord.done")
                }
            }
            .onAppear {
                FinFlowAutoRecordService.ensureDefaultWallets(in: modelContext)
                FinFlowParserTemplateDefaults.seedTemplatesIfNeeded(in: modelContext)
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .initializeAccount:
                    AccountInitializationView()
                case .mappings:
                    CardTailMappingView()
                case .pending:
                    PendingItemsView()
                case .calibrate(let accountID):
                    BalanceCalibrationView(accountID: accountID)
                case .guide:
                    ShortcutGuideView()
                }
            }
            .sheet(item: $billPreview) { preview in
                BillImportPreviewView(preview: preview)
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.commaSeparatedText, .plainText, .data],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    // MARK: Toggles

    private var toggleCard: some View {
        VStack(spacing: 14) {
            Toggle(isOn: $autoRecordEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("消费自动记录")
                        .font(FinFlowFont.strong)
                        .foregroundStyle(FinFlowColor.ink)
                    Text("快捷指令、短信文本与截图只在你触发时记录")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
            }
            .tint(FinFlowColor.brandInk)

            Rectangle()
                .fill(FinFlowColor.hairline)
                .frame(height: 0.5)

            Toggle(isOn: $screenshotEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("支付后截图记账")
                        .font(FinFlowFont.strong)
                        .foregroundStyle(FinFlowColor.ink)
                    Text("支付后截个图，自动记一笔")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
            }
            .tint(FinFlowColor.brandInk)
            .accessibilityIdentifier("autoRecord.screenshotToggle")
        }
        .padding(16)
        .ffInputCard()
    }

    // MARK: Account baseline

    private var accountBaselineCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("账户初始化与余额")
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                Spacer()
                Button("初始化账户") {
                    activeSheet = .initializeAccount
                }
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.brandInk)
                .accessibilityIdentifier("autoRecord.initializeAccount")
            }

            if accounts.isEmpty {
                Text("还没有账户。初始化账户并填写初始余额后，才会开始自动记账。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
            } else {
                ForEach(accounts) { account in
                    accountRow(account)
                    if account.id != accounts.last?.id {
                        Rectangle()
                            .fill(FinFlowColor.hairline)
                            .frame(height: 0.5)
                    }
                }
            }
        }
        .padding(16)
        .ffInputCard()
    }

    private func accountRow(_ account: Account) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: account.icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(FinFlowColor.brandInk)
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(FinFlowColor.surfaceMuted)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(account.name)
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                Text(accountSubtitle(account))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Button("校准") {
                activeSheet = .calibrate(account.id)
            }
            .font(FinFlowFont.caption.weight(.semibold))
            .foregroundStyle(FinFlowColor.brandInk)
            .accessibilityIdentifier("autoRecord.calibrate.\(account.name)")
        }
    }

    private func accountSubtitle(_ account: Account) -> String {
        var parts: [String] = []
        if let tail = account.lastFourDigits, !tail.isEmpty {
            parts.append("尾号 \(tail)")
        }
        parts.append(account.dataSource.title)
        if let synced = account.lastSyncedAt {
            parts.append("上次同步 \(FinFlowFormat.relativeDay(synced))")
        } else {
            parts.append("尚未同步")
        }
        parts.append(account.lastCalibratedAt == nil ? "未校准" : "已校准")
        return parts.joined(separator: " · ")
    }

    // MARK: Bill import

    private var importCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("导入官方账单")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)

            HStack(spacing: 10) {
                importButton(title: "导入微信账单", symbol: "doc.text", source: .wechatBill)
                importButton(title: "导入支付宝账单", symbol: "doc.on.doc", source: .alipayBill)
            }

            if let importError {
                Text(LocalizedStringKey(importError))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.expense)
            }

            Text("支持 UTF-8 / GBK 的 CSV 账单；导入前预览新增、重复与失败数量，原始文件解析后不保存。")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .ffInputCard()
    }

    private func importButton(title: String, symbol: String, source: FinFlowImportSource) -> some View {
        Button {
            importError = nil
            pendingImportSource = source
            FinFlowAutoRecordService.ensureDefaultWallets(in: modelContext)
            showImporter = true
        } label: {
            Label(LocalizedStringKey(title), systemImage: symbol)
                .font(FinFlowFont.caption.weight(.semibold))
                .foregroundStyle(FinFlowColor.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(
                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        .fill(FinFlowColor.surfaceMuted)
                )
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
        .accessibilityIdentifier(source == .wechatBill ? "autoRecord.importWeChat" : "autoRecord.importAlipay")
    }

    // MARK: Paste / text recognition

    private var textRecordCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("识别并记录")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)

            TextEditor(text: $messageText)
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.ink)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 96)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: FinFlowRadius.input, style: .continuous)
                        .fill(FinFlowColor.surfaceMuted)
                )
                .overlay(alignment: .topLeading) {
                    if messageText.isEmpty {
                        Text("粘贴银行短信、微信或支付宝支付信息")
                            .font(FinFlowFont.body)
                            .foregroundStyle(FinFlowColor.textTertiary)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 18)
                            .allowsHitTesting(false)
                    }
                }
                .accessibilityIdentifier("autoRecord.text")

            Button {
                recordText()
            } label: {
                Text("识别并记录")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.onBrand)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                            .fill(FinFlowColor.brand)
                    )
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97))
            .disabled(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("autoRecord.import")

            if let errorMessage {
                Text(LocalizedStringKey(errorMessage))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.expense)
                    .accessibilityIdentifier("autoRecord.error")
            }

            if let resultMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: resultIsSuccess ? "checkmark.circle.fill" : "info.circle.fill")
                        .foregroundStyle(resultIsSuccess ? FinFlowColor.brandInk : FinFlowColor.warning)
                    Text(resultMessage)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("autoRecord.result")
            }
        }
        .padding(16)
        .ffInputCard()
    }

    // MARK: Tools

    private var toolsCard: some View {
        VStack(spacing: 0) {
            toolRow(
                title: "尾号映射管理",
                subtitle: "为同一银行的多张卡登记尾号",
                symbol: "creditcard",
                identifier: "autoRecord.mappings"
            ) {
                activeSheet = .mappings
            }
            divider
            toolRow(
                title: "待确认交易",
                subtitle: "缺少尾号、未登记尾号或识别失败",
                symbol: "tray.full",
                identifier: "autoRecord.pending",
                badge: pendingCount
            ) {
                activeSheet = .pending
            }
            divider
            toolRow(
                title: "快捷指令配置",
                subtitle: "短信自动化与截图自动化",
                symbol: "square.and.arrow.up.on.square",
                identifier: "autoRecord.guide"
            ) {
                activeSheet = .guide
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .ffInputCard()
    }

    private var divider: some View {
        Rectangle()
            .fill(FinFlowColor.hairline)
            .frame(height: 0.5)
    }

    private func toolRow(
        title: String,
        subtitle: String,
        symbol: String,
        identifier: String,
        badge: Int = 0,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            FinFlowHaptics.selection()
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey(title))
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    Text(LocalizedStringKey(subtitle))
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
                Spacer(minLength: 8)
                if badge > 0 {
                    Text("\(badge)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .frame(height: 22)
                        .background(Capsule().fill(FinFlowColor.expense))
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(FinFlowColor.textTertiary)
            }
            .frame(minHeight: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private var dataBoundaryNote: some View {
        Text("FinFlow 不会后台拉取微信、支付宝或银行数据，也不会读取系统短信收件箱或其他 App 的通知。所有记录都来自你主动导入的账单、转发的短信或提交的截图，只在本机解析。")
            .font(FinFlowFont.caption)
            .foregroundStyle(FinFlowColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Actions

    private func recordText() {
        errorMessage = nil
        resultMessage = nil
        resultIsSuccess = false
        let outcome = FinFlowAutoRecordEngine.processText(messageText, in: modelContext)
        resultMessage = outcome.summary
        resultIsSuccess = outcome.state == .recorded
        if outcome.state == .recorded {
            messageText = ""
            FinFlowHaptics.success()
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        importError = nil
        switch result {
        case .failure:
            importError = "无法读取账单文件"
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessing = url.startAccessingSecurityScopedResource()
            defer {
                if accessing { url.stopAccessingSecurityScopedResource() }
            }
            guard let account = targetAccount(for: pendingImportSource) else {
                importError = "请先在钱包中初始化对应账户"
                return
            }
            do {
                let data = try Data(contentsOf: url)
                billPreview = try FinFlowAutoRecordEngine.previewBill(
                    data: data,
                    source: pendingImportSource,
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

    private func targetAccount(for source: FinFlowImportSource) -> Account? {
        let all = (try? modelContext.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        switch source {
        case .wechatBill:
            return all.first(where: { $0.type == .wechat }) ?? all.first
        case .alipayBill:
            return all.first(where: { $0.type == .alipay }) ?? all.first
        default:
            return all.first
        }
    }
}
