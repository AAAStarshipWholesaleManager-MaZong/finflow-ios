import AppIntents
import Foundation
import SwiftData

/// App Intents entry points for automatic consumption recording. Shortcuts,
/// Siri and the Action Button can hand a payment message (or structured
/// amount / merchant / card tail) to FinFlow; the shared service matches the
/// card tail or WeChat / Alipay wallet and writes a real transaction.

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

    var channel: PaymentChannel {
        switch self {
        case .wechat: .wechat
        case .alipay: .alipay
        case .bank: .bank
        case .other: .unknown
        }
    }
}

@MainActor
private enum AutoRecordIntentBridge {
    static func record(parsed: ParsedPayment) throws -> AutoRecordResult {
        let session = FinFlowRuntime.session
        guard session.isSignedIn,
              let account = session.accountSession,
              account.kind == .email else {
            throw AutoRecordError.notSignedIn
        }
        FinFlowAccountStore.prepare(
            account: account,
            remoteLedger: session.remoteLedgerSnapshot
        )
        let container = FinFlowAccountStore.container(for: account.accountID)
        return try FinFlowAutoRecordService.record(parsed, in: container.mainContext)
    }

    static func record(text: String) throws -> AutoRecordResult {
        let parsed = try FinFlowPaymentParser.parse(text)
        return try record(parsed: parsed)
    }

    static func ensureWallets() {
        let session = FinFlowRuntime.session
        guard session.isSignedIn,
              let account = session.accountSession,
              account.kind == .email else { return }
        FinFlowAccountStore.prepare(
            account: account,
            remoteLedger: session.remoteLedgerSnapshot
        )
        let container = FinFlowAccountStore.container(for: account.accountID)
        FinFlowAutoRecordService.ensureDefaultWallets(in: container.mainContext)
    }
}

struct RecordPaymentTextIntent: AppIntent {
    static var title: LocalizedStringResource = "导入消费信息"
    static var description = IntentDescription(
        "解析微信、支付宝或银行消费信息，自动匹配尾号或钱包账户并记一笔。"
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
    var text: String = ""

    init() {}

    init(text: String) {
        self.text = text
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let input = text
        let result = try await MainActor.run {
            try AutoRecordIntentBridge.record(text: input)
        }
        return .result(dialog: "\(dialogText(result))")
    }

    private func dialogText(_ result: AutoRecordResult) -> String {
        if result.duplicated { return "这笔消费已经记录过了" }
        return "已记录\(result.kind == .income ? "收入" : "支出") \(FinFlowFormat.money(result.amount)) 到\(result.accountName)"
    }
}

struct RecordPaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "记录一笔消费"
    static var description = IntentDescription(
        "从金额、商户、来源和卡号尾号直接记一笔消费，匹配对应尾号的银行卡或微信 / 支付宝。"
    )
    static var openAppWhenRun: Bool = false

    @Parameter(title: "金额")
    var amount: Double = 0

    @Parameter(title: "商户或备注")
    var merchant: String = ""

    @Parameter(title: "支付来源")
    var source: PaymentSourceAppEnum = .other

    @Parameter(title: "银行卡尾号（后四位）")
    var cardTail: String?

    @Parameter(title: "是收入吗")
    var isIncome: Bool = false

    init() {}

    init(
        amount: Double,
        merchant: String,
        source: PaymentSourceAppEnum,
        cardTail: String? = nil,
        isIncome: Bool = false
    ) {
        self.amount = amount
        self.merchant = merchant
        self.source = source
        self.cardTail = cardTail
        self.isIncome = isIncome
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let raw = "\(source == .wechat ? "微信支付" : (source == .alipay ? "支付宝" : "银行")) "
            + "\(isIncome ? "收款" : "消费") \(FinFlowFormat.money(Decimal(amount))) "
            + "\(cardTail.map { "尾号\($0)" } ?? "") "
            + "商户 \(merchant)"
        let result = try await MainActor.run {
            var payment = try FinFlowPaymentParser.parse(raw)
            // Structured values win over anything the parser inferred.
            payment = ParsedPayment(
                amount: payment.amount,
                kind: isIncome ? .income : .expense,
                channel: source.channel,
                cardTail: Self.normalizedTail(cardTail) ?? payment.cardTail,
                merchant: merchant.isEmpty ? nil : merchant,
                rawText: payment.rawText
            )
            return try AutoRecordIntentBridge.record(parsed: payment)
        }
        let message = result.duplicated
            ? "这笔消费已经记录过了"
            : "已记录\(result.kind == .income ? "收入" : "支出") \(FinFlowFormat.money(result.amount)) 到\(result.accountName)"
        return .result(dialog: "\(message)")
    }

    private static func normalizedTail(_ raw: String?) -> String? {
        let digits = (raw ?? "").filter(\.isNumber)
        guard digits.count >= 4 else { return nil }
        return String(digits.suffix(4))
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
    }
}
