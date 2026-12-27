import AppIntents
import Foundation
import SwiftData
import UniformTypeIdentifiers

/// App Intents entry points for automatic consumption recording. Shortcuts,
/// Siri and the Action Button hand FinFlow a payment message, a bank SMS or an
/// order screenshot; the shared engine matches the card tail or WeChat /
/// Alipay wallet, writes a real transaction, or queues a pending item.

enum PaymentSourceAppEnum: String, AppEnum {
    case wechat
    case alipay
    case bank
    case other

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "支付来源"

    static var caseDisplayRepresentations: [PaymentSourceAppEnum: DisplayRepresentation] = [
        .wechat: "微信支付",
        .alipay: "支付宝",
        .bank: "银行卡",
        .other: "其他"
    ]
}

struct FinFlowIntentError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

@MainActor
private enum AutoRecordIntentBridge {
    static func accountContext() throws -> ModelContext {
        let session = FinFlowRuntime.session
        guard session.isSignedIn,
              let account = session.accountSession,
              account.kind == .email else {
            throw FinFlowIntentError(message: "请先登录 FinFlow 后再自动记账")
        }
        FinFlowAccountStore.prepare(
            account: account,
            remoteLedger: session.remoteLedgerSnapshot
        )
        let container = FinFlowAccountStore.container(for: account.accountID)
        return container.mainContext
    }

    static func recordText(_ text: String, sender: String? = nil) throws -> AutoRecordOutcome {
        let context = try accountContext()
        return FinFlowAutoRecordEngine.processText(text, sender: sender, in: context)
    }

    static func recordScreenshot(data: Data) async throws -> AutoRecordOutcome {
        let context = try accountContext()
        return await FinFlowAutoRecordEngine.processScreenshot(imageData: data, in: context)
    }

    static func ensureWallets() {
        guard let context = try? accountContext() else { return }
        FinFlowAutoRecordService.ensureDefaultWallets(in: context)
    }

    static func screenshotData(from file: IntentFile) throws -> Data {
        guard let url = file.fileURL else {
            throw FinFlowIntentError(message: "没有收到截图文件")
        }
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing { url.stopAccessingSecurityScopedResource() }
        }
        do {
            return try Data(contentsOf: url)
        } catch {
            throw FinFlowIntentError(message: "截图文件无法读取")
        }
    }
}

private func intentDialog(for outcome: AutoRecordOutcome) -> String {
    switch outcome.state {
    case .recorded:
        return "已记录：\(outcome.summary)"
    case .pending:
        return "待确认：\(outcome.summary)"
    case .duplicate:
        return "已跳过：\(outcome.summary)"
    case .disabled:
        return outcome.summary
    }
}

struct RecordPaymentTextIntent: AppIntent {
    static var title: LocalizedStringResource = "导入消费信息"
    static var description = IntentDescription(
        "解析微信、支付宝或银行消费信息，自动匹配尾号或钱包账户并记一笔；无法确定时进入待确认。"
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "支付或银行信息",
        description: "例如：微信支付 消费 ¥28.50；招商银行尾号1234消费100元",
        inputOptions: String.IntentInputOptions(
            keyboardType: .default,
            capitalizationType: .none,
            multiline: true,
            autocorrect: false,
            smartQuotes: false,
            smartDashes: false
        )
    )
    var text: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let input = text
        do {
            let outcome = try await MainActor.run {
                try AutoRecordIntentBridge.recordText(input)
            }
            return .result(dialog: "\(intentDialog(for: outcome))")
        } catch {
            return .result(dialog: "\(error.localizedDescription)")
        }
    }
}

struct RecordPaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "记录一笔消费"
    static var description = IntentDescription(
        "从金额、商户、来源和卡号尾号直接记一笔消费，匹配对应尾号的银行卡或微信 / 支付宝。"
    )
    static var openAppWhenRun: Bool = false

    @Parameter(title: "金额")
    var amount: Double

    @Parameter(title: "商户或备注")
    var merchant: String

    @Parameter(title: "支付来源")
    var source: PaymentSourceAppEnum

    @Parameter(title: "银行卡尾号（后四位）")
    var cardTail: String?

    @Parameter(title: "是收入吗")
    var isIncome: Bool

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let sourcePrefix: String
        switch source {
        case .wechat: sourcePrefix = "微信支付"
        case .alipay: sourcePrefix = "支付宝"
        case .bank: sourcePrefix = "银行"
        case .other: sourcePrefix = "支付"
        }
        let tail = Self.normalizedTail(cardTail)
        let raw = "\(sourcePrefix) \(isIncome ? "收入" : "消费") \(FinFlowFormat.money(Decimal(amount))) "
            + "\(tail.map { "尾号\($0)" } ?? "") 商户 \(merchant)"
        do {
            let outcome = try await MainActor.run {
                try AutoRecordIntentBridge.recordText(raw)
            }
            return .result(dialog: "\(intentDialog(for: outcome))")
        } catch {
            return .result(dialog: "\(error.localizedDescription)")
        }
    }

    private static func normalizedTail(_ raw: String?) -> String? {
        let digits = (raw ?? "").filter(\.isNumber)
        guard digits.count >= 4 else { return nil }
        return String(digits.suffix(4))
    }
}

/// Receives the text of a bank SMS forwarded by a Shortcuts personal
/// automation. The parser is local and template-versioned; a missing or
/// unknown tail is queued as pending instead of being forced into an account.
struct ImportBankSMSIntent: AppIntent {
    static var title: LocalizedStringResource = "通过短信自动化记录银行卡消费"
    static var description = IntentDescription(
        "接收快捷指令转发的银行短信文本，本地解析金额、方向、余额、尾号和商户；尾号缺失或未登记时进入待确认队列。"
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "短信内容",
        description: "快捷指令将「短信」操作的正文传入这里",
        inputOptions: String.IntentInputOptions(
            keyboardType: .default,
            capitalizationType: .none,
            multiline: true,
            autocorrect: false,
            smartQuotes: false,
            smartDashes: false
        )
    )
    var smsText: String

    @Parameter(title: "发送号码")
    var sender: String?

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let input = smsText
        let senderValue = sender
        do {
            let outcome = try await MainActor.run {
                try AutoRecordIntentBridge.recordText(input, sender: senderValue)
            }
            return .result(dialog: "\(intentDialog(for: outcome))")
        } catch {
            return .result(dialog: "\(error.localizedDescription)")
        }
    }
}

/// Receives a payment-result screenshot from the "截屏时" automation or the
/// share sheet, runs Vision OCR entirely on-device, and records or queues it.
/// Repeated triggers of the same image are ignored by the screenshot hash.
struct ImportOrderScreenshotIntent: AppIntent {
    static var title: LocalizedStringResource = "支付后截个图，自动记一笔"
    static var description = IntentDescription(
        "对支付订单截图做本地 OCR，识别金额、商户和支付方式并自动记账；同一截图不会重复入账，识别失败会进入待确认。"
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "订单截图",
        supportedContentTypes: [.image],
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var image: IntentFile

    func perform() async throws -> some IntentResult & ProvidesDialog {
        do {
            let data = try await MainActor.run {
                try AutoRecordIntentBridge.screenshotData(from: image)
            }
            let outcome = try await AutoRecordIntentBridge.recordScreenshot(data: data)
            return .result(dialog: "\(intentDialog(for: outcome))")
        } catch {
            return .result(dialog: "\(error.localizedDescription)")
        }
    }
}

struct PrepareAutoRecordIntent: AppIntent {
    static var title: LocalizedStringResource = "开启自动记录默认钱包"
    static var description = IntentDescription("在 FinFlow 中创建并启用微信支付与支付宝自动记录账户。")
    static var openAppWhenRun: Bool = true

    init() {}

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run {
            AutoRecordIntentBridge.ensureWallets()
        }
        return .result(dialog: "微信支付与支付宝已准备好自动记录")
    }
}

struct FinFlowShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RecordPaymentTextIntent(),
            phrases: [
                "用 \(.applicationName) 导入消费信息",
                "让 \(.applicationName) 记一笔"
            ],
            shortTitle: "导入消费信息",
            systemImageName: "square.and.arrow.down"
        )
        AppShortcut(
            intent: ImportBankSMSIntent(),
            phrases: [
                "用 \(.applicationName) 记录银行卡短信",
                "让 \(.applicationName) 识别银行短信"
            ],
            shortTitle: "短信自动化记账",
            systemImageName: "message.badge"
        )
        AppShortcut(
            intent: ImportOrderScreenshotIntent(),
            phrases: [
                "用 \(.applicationName) 截图记账",
                "让 \(.applicationName) 识别订单截图"
            ],
            shortTitle: "截图记账",
            systemImageName: "viewfinder"
        )
    }
}
