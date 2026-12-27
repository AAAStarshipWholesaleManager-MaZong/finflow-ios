import Foundation
import SwiftData

// MARK: - Outcomes

enum AutoRecordOutcomeState: Equatable {
    case recorded
    case pending
    case duplicate
    case disabled
}

struct AutoRecordOutcome: Identifiable {
    let id = UUID()
    let state: AutoRecordOutcomeState
    let summary: String
    let accountName: String?
    let amount: Decimal?
    let kind: TransactionKind?
    let pendingItemID: UUID?
    let liveActivityTitle: String
    let liveActivitySubtitle: String

    var isSuccess: Bool { state == .recorded }
}

struct BillImportPreview: Identifiable {
    let id = UUID()
    let source: FinFlowImportSource
    let accountID: UUID
    let accountName: String
    let fileName: String?
    let fileHash: String
    let parserVersion: String
    let encodingName: String
    let allRows: [BillTransactionRow]
    let newRows: [BillTransactionRow]
    let duplicateCount: Int
    let failures: [BillParseFailure]
    let earliest: Date?
    let latest: Date?
    let totalIncome: Decimal
    let totalExpense: Decimal

    var duplicateRowsCount: Int { duplicateCount }
    var failedCount: Int { failures.count }
}

enum AutoRecordEngineError: Error {
    case accountRequired

    var message: String {
        switch self {
        case .accountRequired: "请选择要导入的账户"
        }
    }
}

// MARK: - Engine

/// Central coordinator for incremental auto-recording.
///
/// Sources:
/// - user-pasted / Shortcut bank SMS text (`processText`)
/// - WeChat / Alipay exported bill CSV (`previewBill` + `commitBill`)
/// - payment order screenshot OCR (`processScreenshot`)
///
/// Every path runs the same guards: automation toggle → parse → tail / wallet
/// routing → idempotency → Transaction + provenance. Anything ambiguous is
/// queued as a `PendingItem` instead of being forced into an account.
@MainActor
enum FinFlowAutoRecordEngine {
    // MARK: Toggle

    static let screenshotToggleKey = "finflow.autoRecord.screenshotEnabled"

    static var isEnabled: Bool {
        if let stored = UserDefaults.standard.object(forKey: FinFlowAutoRecordService.enabledKey) as? Bool {
            return stored
        }
        return true
    }

    static var isScreenshotEnabled: Bool {
        if let stored = UserDefaults.standard.object(forKey: screenshotToggleKey) as? Bool {
            return stored
        }
        return true
    }

    // MARK: Text / SMS

    @discardableResult
    static func processText(
        _ text: String,
        sender: String? = nil,
        in context: ModelContext
    ) -> AutoRecordOutcome {
        guard isEnabled else {
            return AutoRecordOutcome(
                state: .disabled,
                summary: "自动记录已关闭",
                accountName: nil,
                amount: nil,
                kind: nil,
                pendingItemID: nil,
                liveActivityTitle: "自动记录已关闭",
                liveActivitySubtitle: "未写入任何流水"
            )
        }
        guard text.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 else {
            return makePending(
                source: .bankSMS,
                rawText: text,
                parsed: nil,
                tail: nil,
                merchant: nil,
                direction: nil,
                paymentMethod: nil,
                reason: .parseFailed,
                imageHash: nil,
                ocrText: nil,
                context: context
            )
        }

        let templates = (try? context.fetch(FetchDescriptor<ParserTemplate>())) ?? []
        let rules = FinFlowParserTemplateDefaults.loadRules(from: templates)
        let parser = FinFlowBankSMSParser()

        let parsedResult: BankSMSParseResult
        do {
            parsedResult = try parser.parse(text, sender: sender, rules: rules)
        } catch let error as BankSMSParseError {
            let reason: PendingReason = (error == .amountMissing) ? .amountNotRecognized : .parseFailed
            return makePending(
                source: .bankSMS,
                rawText: text,
                parsed: nil,
                tail: nil,
                merchant: nil,
                direction: nil,
                paymentMethod: detectWalletName(text),
                reason: reason,
                imageHash: nil,
                ocrText: nil,
                context: context
            )
        } catch {
            return makePending(
                source: .bankSMS,
                rawText: text,
                parsed: nil,
                tail: nil,
                merchant: nil,
                direction: nil,
                paymentMethod: nil,
                reason: .parseFailed,
                imageHash: nil,
                ocrText: nil,
                context: context
            )
        }

        // Idempotency key for this exact message.
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
        let externalKey = "sms|" + FinFlowHashing.sha256Hex(normalized)
        if transactionExists(externalKey: externalKey, in: context) {
            return duplicateOutcome(
                amount: parsedResult.amount,
                kind: parsedResult.kind,
                accountName: nil
            )
        }

        // A pending copy of the same message already queues: don't queue twice.
        if let existingPending = fetchPending(in: context).first(where: {
            $0.status == .pending && $0.rawTextRedacted == parsedResult.rawRedacted
        }) {
            return AutoRecordOutcome(
                state: .duplicate,
                summary: "已在待确认队列中",
                accountName: nil,
                amount: parsedResult.amount,
                kind: parsedResult.kind,
                pendingItemID: existingPending.id,
                liveActivityTitle: "等待确认",
                liveActivitySubtitle: "同一信息不会重复入账"
            )
        }

        let walletType = detectWalletType(text)
        let account = resolveAccount(
            tail: parsedResult.tail,
            walletType: walletType,
            bankName: parsedResult.bankName,
            in: context
        )

        guard let account else {
            let tail = parsedResult.tail
            let reason: PendingReason
            if walletType != nil {
                reason = .accountNotFound
            } else if let tail, !tail.isEmpty {
                reason = .unknownTail
            } else {
                reason = .missingTail
            }
            return makePending(
                source: walletType == .wechat ? .wechatBill : (walletType == .alipay ? .alipayBill : .bankSMS),
                rawText: text,
                parsed: parsedResult,
                tail: tail,
                merchant: parsedResult.merchant,
                direction: parsedResult.kind,
                paymentMethod: walletType == nil ? parsedResult.bankName : detectWalletName(text),
                reason: reason,
                imageHash: nil,
                ocrText: nil,
                context: context
            )
        }

        guard account.autoRecordEnabled != false else {
            return AutoRecordOutcome(
                state: .disabled,
                summary: "该账户的自动记录已关闭",
                accountName: account.name,
                amount: parsedResult.amount,
                kind: parsedResult.kind,
                pendingItemID: nil,
                liveActivityTitle: "已跳过",
                liveActivitySubtitle: "\(account.name) 未开启自动记录"
            )
        }

        let category = suggestCategory(text: (parsedResult.merchant ?? "") + " " + text, kind: parsedResult.kind, in: context)
        let source: FinFlowTransactionSource
        if walletType == .wechat { source = .shortcutText }
        else if walletType == .alipay { source = .shortcutText }
        else { source = .bankSMS }
        let note = parsedResult.merchant?.isEmpty == false ? parsedResult.merchant! : parsedResult.bankName
        let transaction = Transaction(
            amount: parsedResult.amount,
            kind: parsedResult.kind,
            date: parsedResult.occurredAt,
            note: note,
            tags: ["自动记录", source.title],
            account: account,
            category: category,
            source: source,
            externalTransactionId: externalKey,
            status: .confirmed,
            rawReference: parsedResult.rawRedacted
        )
        context.insert(transaction)
        account.lastSyncedAt = parsedResult.occurredAt
        mergeDataSource(source.transactionSource, into: account)
        try? context.save()

        let summary = "\(parsedResult.kind == .income ? "收入" : "支出") \(FinFlowFormat.money(parsedResult.amount)) · \(note) → \(account.name)"
        FinFlowLiveActivityManager.report(
            title: "已记账",
            subtitle: "\(account.name) · \(note)",
            amountText: "\(parsedResult.kind == .income ? "+" : "-")\(FinFlowFormat.money(parsedResult.amount))",
            status: .success
        )
        return AutoRecordOutcome(
            state: .recorded,
            summary: summary,
            accountName: account.name,
            amount: parsedResult.amount,
            kind: parsedResult.kind,
            pendingItemID: nil,
            liveActivityTitle: "已记账",
            liveActivitySubtitle: summary
        )
    }

    // MARK: Bill import

    static func previewBill(
        data: Data,
        source: FinFlowImportSource,
        fileName: String?,
        accountID: UUID,
        in context: ModelContext
    ) throws -> BillImportPreview {
        let parser = FinFlowBillFileParser()
        let parsed = try parser.parse(data: data, source: source)
        guard let account = fetchAccount(id: accountID, in: context) else {
            throw AutoRecordEngineError.accountRequired
        }
        let transactions = fetchTransactions(in: context)
        let existingExternal = Set(transactions.compactMap(\.externalTransactionId))
        let existingWeak = Set(transactions.compactMap(\.rawReference))
        var seenExternal = Set<String>()
        var seenWeak = Set<String>()
        var newRows: [BillTransactionRow] = []
        var duplicateCount = 0

        for row in parsed.rows {
            if let external = row.externalId, !external.isEmpty {
                let key = "\(source.rawValue)|id|\(external)"
                if existingExternal.contains(key) || seenExternal.contains(key) {
                    duplicateCount += 1
                } else {
                    seenExternal.insert(key)
                    newRows.append(row)
                }
            } else {
                let key = "\(source.rawValue)|weak|\(row.weakKey)"
                if existingWeak.contains(key) || seenWeak.contains(key) {
                    duplicateCount += 1
                } else {
                    seenWeak.insert(key)
                    newRows.append(row)
                }
            }
        }

        let times = parsed.rows.map(\.occurredAt)
        let totalIncome = parsed.rows.filter { $0.kind == .income }.reduce(Decimal.zero) { $0 + $1.amount }
        let totalExpense = parsed.rows.filter { $0.kind == .expense }.reduce(Decimal.zero) { $0 + $1.amount }
        return BillImportPreview(
            source: source,
            accountID: account.id,
            accountName: account.name,
            fileName: fileName,
            fileHash: parsed.fileHash,
            parserVersion: parsed.parserVersion,
            encodingName: parsed.encodingName,
            allRows: parsed.rows,
            newRows: newRows,
            duplicateCount: duplicateCount,
            failures: parsed.failures,
            earliest: times.min(),
            latest: times.max(),
            totalIncome: totalIncome,
            totalExpense: totalExpense
        )
    }

    @discardableResult
    static func commitBill(
        _ preview: BillImportPreview,
        in context: ModelContext
    ) throws -> ImportBatch {
        guard let account = fetchAccount(id: preview.accountID, in: context) else {
            throw AutoRecordEngineError.accountRequired
        }
        // Recompute duplicates at commit time so a second import of the same
        // file inside the same session is still idempotent.
        let transactions = fetchTransactions(in: context)
        let existingExternal = Set(transactions.compactMap(\.externalTransactionId))
        let existingWeak = Set(transactions.compactMap(\.rawReference))
        let batch = ImportBatch(
            source: preview.source,
            fileHash: preview.fileHash,
            parserVersion: preview.parserVersion,
            newCount: 0,
            duplicateCount: 0,
            failedCount: preview.failedCount,
            rawFileDeleted: true,
            fileName: preview.fileName,
            accountID: account.id
        )
        context.insert(batch)

        var newCount = 0
        var duplicateCount = preview.duplicateCount
        for row in preview.newRows {
            let key: String
            let dedupe: String
            if let external = row.externalId, !external.isEmpty {
                key = "\(preview.source.rawValue)|id|\(external)"
                dedupe = key
                if existingExternal.contains(key) { duplicateCount += 1; continue }
            } else {
                key = "\(preview.source.rawValue)|weak|\(row.weakKey)"
                dedupe = key
                if existingWeak.contains(key) { duplicateCount += 1; continue }
            }
            if transactions.contains(where: { $0.externalTransactionId == dedupe }) {
                duplicateCount += 1
                continue
            }
            let category = suggestCategory(
                text: row.displayMerchant + " " + row.item,
                kind: row.kind,
                in: context
            )
            let transaction = Transaction(
                amount: row.amount,
                kind: row.kind,
                date: row.occurredAt,
                note: row.displayMerchant,
                tags: ["导入", preview.source.title],
                account: account,
                category: category,
                source: preview.source.transactionSource,
                externalTransactionId: row.externalId == nil ? nil : key,
                importBatchId: batch.id,
                status: .confirmed,
                rawReference: row.externalId == nil ? key : nil
            )
            context.insert(transaction)
            newCount += 1
        }
        batch.newCount = newCount
        batch.duplicateCount = duplicateCount
        batch.failedCount = preview.failedCount
        account.lastSyncedAt = Date()
        mergeDataSource(preview.source.transactionSource, into: account)
        try context.save()
        return batch
    }

    static func revertBatch(_ batch: ImportBatch, in context: ModelContext) {
        let all = fetchTransactions(in: context)
        for transaction in all where transaction.importBatchId == batch.id {
            context.delete(transaction)
        }
        batch.reverted = true
        try? context.save()
    }

    // MARK: Screenshot

    @discardableResult
    static func processScreenshot(
        imageData: Data,
        sourceApp: String? = nil,
        in context: ModelContext
    ) async -> AutoRecordOutcome {
        guard isEnabled, isScreenshotEnabled else {
            return AutoRecordOutcome(
                state: .disabled,
                summary: "截图自动记录已关闭",
                accountName: nil,
                amount: nil,
                kind: nil,
                pendingItemID: nil,
                liveActivityTitle: "截图记账已关闭",
                liveActivitySubtitle: "未写入任何流水"
            )
        }
        let imageHash = FinFlowHashing.sha256Hex(imageData)
        let existingRecords = (try? context.fetch(FetchDescriptor<ScreenshotParseRecord>())) ?? []
        if existingRecords.contains(where: { $0.imageHash == imageHash }) {
            return duplicateOutcome(amount: nil, kind: nil, accountName: nil, title: "这张截图已经处理过")
        }

        let parser = FinFlowOrderScreenshotParser()
        do {
            let parsed = try await parser.parse(imageData: imageData, sourceApp: sourceApp)
            let walletType = detectWalletType(parsed.paymentMethod ?? "")
            let account = resolveAccount(
                tail: parsed.tail,
                walletType: walletType,
                bankName: nil,
                in: context
            )
            if let account {
                guard account.autoRecordEnabled != false else {
                    recordScreenshot(imageHash: imageHash, ocr: parsed.rawRedacted, parsed: parsed, status: .ignored, isDuplicate: false, pendingID: nil, in: context)
                    try? context.save()
                    return AutoRecordOutcome(
                        state: .disabled,
                        summary: "该账户的自动记录已关闭",
                        accountName: account.name,
                        amount: parsed.amount,
                        kind: parsed.kind,
                        pendingItemID: nil,
                        liveActivityTitle: "已跳过",
                        liveActivitySubtitle: "\(account.name) 未开启自动记录"
                    )
                }
                let category = suggestCategory(text: (parsed.merchant ?? "") + " " + parsed.rawRedacted, kind: parsed.kind, in: context)
                let note = parsed.merchant?.isEmpty == false ? parsed.merchant! : "截图记账"
                let transaction = Transaction(
                    amount: parsed.amount,
                    kind: parsed.kind,
                    date: parsed.occurredAt,
                    note: note,
                    tags: ["自动记录", "截图"],
                    account: account,
                    category: category,
                    source: .orderScreenshot,
                    externalTransactionId: "screenshot|\(imageHash)",
                    status: .confirmed,
                    rawReference: parsed.rawRedacted
                )
                context.insert(transaction)
                account.lastSyncedAt = Date()
                mergeDataSource(.orderScreenshot, into: account)
                recordScreenshot(imageHash: imageHash, ocr: parsed.rawRedacted, parsed: parsed, status: .confirmed, isDuplicate: false, pendingID: nil, in: context)
                try? context.save()
                let summary = "\(parsed.kind == .income ? "收入" : "支出") \(FinFlowFormat.money(parsed.amount)) · \(note) → \(account.name)"
                FinFlowLiveActivityManager.report(
                    title: "已记账",
                    subtitle: "\(account.name) · \(note)",
                    amountText: "\(parsed.kind == .income ? "+" : "-")\(FinFlowFormat.money(parsed.amount))",
                    status: .success
                )
                return AutoRecordOutcome(
                    state: .recorded,
                    summary: summary,
                    accountName: account.name,
                    amount: parsed.amount,
                    kind: parsed.kind,
                    pendingItemID: nil,
                    liveActivityTitle: "已记账",
                    liveActivitySubtitle: summary
                )
            }

            let reason: PendingReason
            if parsed.paymentMethod == nil && parsed.tail == nil {
                reason = .missingTail
            } else if parsed.tail != nil {
                reason = .unknownTail
            } else {
                reason = .accountNotFound
            }
            let pending = makePending(
                source: .orderScreenshot,
                rawText: "截图记账：\(parsed.merchant ?? "未识别商户") \(FinFlowFormat.money(parsed.amount))",
                parsed: nil,
                tail: parsed.tail,
                merchant: parsed.merchant,
                direction: parsed.kind,
                paymentMethod: parsed.paymentMethod,
                reason: reason,
                imageHash: imageHash,
                ocrText: parsed.rawRedacted,
                context: context,
                amountOverride: parsed.amount,
                timeOverride: parsed.occurredAt
            )
            recordScreenshot(imageHash: imageHash, ocr: parsed.rawRedacted, parsed: parsed, status: .pending, isDuplicate: false, pendingID: pending.pendingItemID, in: context)
            try? context.save()
            return pending
        } catch {
            let message: String
            if let parseError = error as? OrderParseError { message = parseError.message }
            else if let screenshotError = error as? ScreenshotParseError { message = screenshotError.message }
            else { message = "截图解析失败" }
            let reason: PendingReason = (error as? OrderParseError) == .amountMissing ? .amountNotRecognized : .parseFailed
            let pending = makePending(
                source: .orderScreenshot,
                rawText: "截图记账：\(message)",
                parsed: nil,
                tail: nil,
                merchant: nil,
                direction: nil,
                paymentMethod: nil,
                reason: reason,
                imageHash: imageHash,
                ocrText: nil,
                context: context
            )
            recordScreenshot(imageHash: imageHash, ocr: "", parsed: nil, status: .pending, isDuplicate: false, pendingID: pending.pendingItemID, in: context)
            try? context.save()
            return pending
        }
    }

    private static func recordScreenshot(
        imageHash: String,
        ocr: String,
        parsed: OrderParseResult?,
        status: PendingStatus,
        isDuplicate: Bool,
        pendingID: UUID?,
        in context: ModelContext
    ) {
        context.insert(
            ScreenshotParseRecord(
                imageHash: imageHash,
                ocrTextRedacted: ocr,
                parsedAmount: parsed?.amount,
                parsedMerchant: parsed?.merchant,
                parsedTime: parsed?.occurredAt,
                sourceApp: parsed?.sourceApp,
                status: status,
                isDuplicate: isDuplicate,
                pendingItemID: pendingID
            )
        )
    }

    // MARK: Pending queue

    static func fetchPending(in context: ModelContext) -> [PendingItem] {
        let descriptor = FetchDescriptor<PendingItem>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    static func pendingCount(in context: ModelContext) -> Int {
        fetchPending(in: context).filter { $0.status == .pending }.count
    }

    static func confirmPending(
        _ item: PendingItem,
        accountID: UUID,
        categoryID: UUID? = nil,
        in context: ModelContext
    ) throws {
        guard item.status == .pending else { return }
        guard let account = fetchAccount(id: accountID, in: context) else {
            throw AutoRecordEngineError.accountRequired
        }
        let amount = item.parsedAmount ?? 0
        let kind = item.parsedDirection ?? .expense
        let category: Category?
        if let categoryID {
            category = fetchCategory(id: categoryID, in: context)
        } else {
            category = suggestCategory(text: (item.parsedMerchant ?? "") + " " + item.rawTextRedacted, kind: kind, in: context)
        }
        let transaction = Transaction(
            amount: amount,
            kind: kind,
            date: item.parsedTime ?? item.createdAt,
            note: item.parsedMerchant?.isEmpty == false ? item.parsedMerchant! : "待确认交易",
            tags: ["待确认"],
            account: account,
            category: category,
            source: item.source.transactionSource,
            externalTransactionId: "pending|\(item.id.uuidString)",
            status: .confirmed,
            rawReference: item.rawTextRedacted
        )
        context.insert(transaction)
        item.status = .confirmed
        item.resolvedTransactionID = transaction.id
        let records = (try? context.fetch(FetchDescriptor<ScreenshotParseRecord>())) ?? []
        for record in records where record.pendingItemID == item.id {
            record.status = .confirmed
        }
        // Learn the mapping once the user confirms a previously unknown tail.
        if let tail = item.parsedTail, !tail.isEmpty,
           account.type.isBankCardStyle,
           !tailMappingExists(tail: tail, accountID: account.id, in: context) {
            context.insert(
                CardTailMapping(
                    bankName: account.routingBankName,
                    tailNumber: tail,
                    accountID: account.id,
                    cardType: account.type.cardFaceTitle
                )
            )
        }
        mergeDataSource(item.source.transactionSource, into: account)
        try context.save()
    }

    static func ignorePending(_ item: PendingItem, in context: ModelContext) {
        guard item.status == .pending else { return }
        item.status = .ignored
        let records = (try? context.fetch(FetchDescriptor<ScreenshotParseRecord>())) ?? []
        for record in records where record.pendingItemID == item.id {
            record.status = .ignored
        }
        try? context.save()
    }

    // MARK: Balance calibration

    @discardableResult
    static func calibrate(
        account: Account,
        actualBalance: Decimal,
        in context: ModelContext
    ) throws -> BalanceAdjustment {
        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        let transactions = (try? context.fetch(FetchDescriptor<Transaction>())) ?? []
        let transfers = (try? context.fetch(FetchDescriptor<Transfer>())) ?? []
        let balances = FinanceCalculator.balances(
            accounts: accounts,
            transactions: transactions,
            transfers: transfers
        )
        let expected = balances[account.id] ?? account.initialBalance
        let difference = actualBalance - expected
        var adjustmentTransactionID: UUID?
        if difference != 0 {
            let transaction = Transaction(
                amount: abs(difference),
                kind: difference > 0 ? .income : .expense,
                date: Date(),
                note: "余额校准",
                tags: ["余额校准"],
                account: account,
                category: nil,
                source: .balanceAdjustment,
                status: .confirmed,
                rawReference: "expected=\(expected);actual=\(actualBalance)"
            )
            context.insert(transaction)
            adjustmentTransactionID = transaction.id
        }
        let adjustment = BalanceAdjustment(
            accountID: account.id,
            expectedBalance: expected,
            actualBalance: actualBalance,
            difference: difference,
            transactionID: adjustmentTransactionID
        )
        context.insert(adjustment)
        account.lastCalibratedAt = Date()
        account.lastBalance = actualBalance
        account.lastSyncedAt = Date()
        try context.save()
        return adjustment
    }

    // MARK: Routing & helpers

    static func resolveAccount(
        tail: String?,
        walletType: AccountType?,
        bankName: String?,
        in context: ModelContext
    ) -> Account? {
        let accounts = (try? context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []

        if let tail, !tail.isEmpty {
            let mappings = (try? context.fetch(FetchDescriptor<CardTailMapping>())) ?? []
            let matching = mappings.filter { $0.tailNumber == tail }
            let scoped: [CardTailMapping]
            if let bankName, !bankName.isEmpty {
                let exact = matching.filter { mapping in
                    mapping.bankName == bankName
                        || mapping.bankName.contains(bankName)
                        || bankName.contains(mapping.bankName)
                        || bankName.replacingOccurrences(of: "中国", with: "") == mapping.bankName
                }
                scoped = exact.isEmpty ? matching : exact
            } else {
                scoped = matching
            }
            if scoped.count == 1, let mapping = scoped.first,
               let account = accounts.first(where: { $0.id == mapping.accountID }) {
                return account
            }
            if scoped.count > 1 {
                // Tail collision: only route when the bank name disambiguates.
                if let bankName, !bankName.isEmpty {
                    let exact = scoped.filter {
                        $0.bankName == bankName || $0.bankName.contains(bankName) || bankName.contains($0.bankName)
                    }
                    if exact.count == 1, let mapping = exact.first,
                       let account = accounts.first(where: { $0.id == mapping.accountID }) {
                        return account
                    }
                }
                return nil
            }
            // Legacy accounts that recorded the tail but never had a mapping.
            if let account = accounts.first(where: {
                $0.type.isBankCardStyle
                    && String(($0.lastFourDigits ?? "").filter(\.isNumber).suffix(4)) == tail
            }) {
                return account
            }
        }

        if let walletType {
            if let existing = accounts.first(where: { $0.type == walletType }) {
                return existing
            }
            FinFlowAutoRecordService.ensureDefaultWallets(in: context)
            let refreshed = (try? context.fetch(FetchDescriptor<Account>())) ?? []
            return refreshed.first(where: { $0.type == walletType })
        }
        return nil
    }

    static func suggestCategory(text: String, kind: TransactionKind, in context: ModelContext) -> Category? {
        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let pool = categories.filter { $0.kind == kind }
        let keywordMap: [(String, [String])] = [
            ("餐饮美食", ["餐", "饭", "咖啡", "奶茶", "外卖", "肯德基", "麦当劳", "星巴克", "食堂", "面馆", "瑞幸"]),
            ("交通出行", ["地铁", "公交", "打车", "滴滴", "高铁", "火车", "机票", "加油", "停车", "出行"]),
            ("购物消费", ["淘宝", "天猫", "京东", "拼多多", "超市", "商场", "购物", "便利店", "美团"]),
            ("日常生活", ["水电", "燃气", "话费", "宽带", "物业", "快递"]),
            ("娱乐休闲", ["电影", "游戏", "视频", "音乐", "会员"]),
            ("医疗健康", ["医院", "药", "体检", "诊所"]),
            ("工资收入", ["工资", "薪资", "代发"]),
            ("其他收入", ["退款"])
        ]
        for (name, keywords) in keywordMap where keywords.contains(where: { text.contains($0) }) {
            if let match = pool.first(where: { $0.name.contains(name) || name.contains($0.name) }) {
                return match
            }
        }
        return pool.first(where: { $0.isDefault }) ?? pool.first
    }

    private static func makePending(
        source: FinFlowImportSource,
        rawText: String,
        parsed: BankSMSParseResult?,
        tail: String?,
        merchant: String?,
        direction: TransactionKind?,
        paymentMethod: String?,
        reason: PendingReason,
        imageHash: String?,
        ocrText: String?,
        context: ModelContext,
        amountOverride: Decimal? = nil,
        timeOverride: Date? = nil
    ) -> AutoRecordOutcome {
        let redacted = parsed?.rawRedacted ?? FinFlowRedaction.redact(rawText)
        // Reuse a pending item for the exact same source/text/image.
        if let existing = fetchPending(in: context).first(where: {
            $0.status == .pending
                && $0.rawTextRedacted == redacted
                && $0.imageHash == imageHash
        }) {
            return AutoRecordOutcome(
                state: .duplicate,
                summary: "已在待确认队列中",
                accountName: nil,
                amount: existing.parsedAmount,
                kind: existing.parsedDirection,
                pendingItemID: existing.id,
                liveActivityTitle: "等待确认",
                liveActivitySubtitle: "同一信息不会重复入队"
            )
        }
        let item = PendingItem(
            source: source,
            rawTextRedacted: redacted,
            parsedAmount: parsed?.amount ?? amountOverride,
            parsedTime: parsed?.occurredAt ?? timeOverride,
            parsedTail: tail,
            parsedMerchant: merchant,
            parsedDirection: direction,
            parsedPaymentMethod: paymentMethod,
            reason: reason,
            imageHash: imageHash,
            ocrTextRedacted: ocrText
        )
        context.insert(item)
        try? context.save()
        let title = "待确认"
        let subtitle: String
        if let amount = item.parsedAmount {
            subtitle = "识别到一笔 \(FinFlowFormat.money(amount)) \(direction == .income ? "收入" : "支出")，等待确认"
        } else {
            subtitle = reason.title
        }
        FinFlowLiveActivityManager.report(
            title: title,
            subtitle: subtitle,
            amountText: item.parsedAmount.map { FinFlowFormat.money($0) } ?? "—",
            status: .pending
        )
        return AutoRecordOutcome(
            state: .pending,
            summary: "\(reason.title)\(item.parsedAmount.map { " · \(FinFlowFormat.money($0))" } ?? "")",
            accountName: nil,
            amount: item.parsedAmount,
            kind: direction,
            pendingItemID: item.id,
            liveActivityTitle: title,
            liveActivitySubtitle: subtitle
        )
    }

    private static func duplicateOutcome(
        amount: Decimal?,
        kind: TransactionKind?,
        accountName: String?,
        title: String = "这笔消费已记录过"
    ) -> AutoRecordOutcome {
        FinFlowLiveActivityManager.report(
            title: "已跳过重复",
            subtitle: title,
            amountText: amount.map { FinFlowFormat.money($0) } ?? "—",
            status: .duplicate
        )
        return AutoRecordOutcome(
            state: .duplicate,
            summary: title,
            accountName: accountName,
            amount: amount,
            kind: kind,
            pendingItemID: nil,
            liveActivityTitle: "已跳过重复",
            liveActivitySubtitle: title
        )
    }

    static func fetchAccount(id: UUID, in context: ModelContext) -> Account? {
        let descriptor = FetchDescriptor<Account>(predicate: #Predicate<Account> { account in
            account.id == id
        })
        return try? context.fetch(descriptor).first
    }

    private static func fetchCategory(id: UUID, in context: ModelContext) -> Category? {
        let all = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        return all.first(where: { $0.id == id })
    }

    private static func fetchTransactions(in context: ModelContext) -> [Transaction] {
        (try? context.fetch(FetchDescriptor<Transaction>())) ?? []
    }

    private static func transactionExists(externalKey: String, in context: ModelContext) -> Bool {
        fetchTransactions(in: context).contains(where: { $0.externalTransactionId == externalKey })
    }

    private static func tailMappingExists(tail: String, accountID: UUID, in context: ModelContext) -> Bool {
        let mappings = (try? context.fetch(FetchDescriptor<CardTailMapping>())) ?? []
        return mappings.contains(where: { $0.tailNumber == tail && $0.accountID == accountID })
    }

    private static func detectWalletType(_ text: String) -> AccountType? {
        if text.contains("银行") || text.contains("尾号") || text.contains("信用卡") || text.contains("储蓄卡") {
            return nil
        }
        if text.contains("微信支付") || text.contains("微信零钱") || text.contains("微信") && text.contains("支付") {
            return .wechat
        }
        if text.contains("支付宝") || text.uppercased().contains("ALIPAY") {
            return .alipay
        }
        return nil
    }

    private static func detectWalletName(_ text: String) -> String? {
        switch detectWalletType(text) {
        case .wechat: return "微信支付"
        case .alipay: return "支付宝"
        default: return nil
        }
    }

    private static func mergeDataSource(_ source: FinFlowTransactionSource, into account: Account) {
        let mapped: FinFlowAccountDataSource
        switch source {
        case .bankSMS: mapped = .bankSMS
        case .wechatBill: mapped = .wechatBill
        case .alipayBill: mapped = .alipayBill
        case .orderScreenshot: mapped = .orderScreenshot
        default: mapped = .manual
        }
        let current = account.dataSource
        if current == .manual {
            account.dataSource = mapped
        } else if current != mapped {
            account.dataSource = .mixed
        }
    }
}
