import Foundation
import SwiftData

// MARK: - Parsed payment

enum PaymentChannel: String, Equatable {
    case wechat
    case alipay
    case bank
    case unknown

    var title: String {
        switch self {
        case .wechat: "微信支付"
        case .alipay: "支付宝"
        case .bank: "银行卡"
        case .unknown: "其他"
        }
    }
}

struct ParsedPayment {
    let amount: Decimal
    let kind: TransactionKind
    let channel: PaymentChannel
    let cardTail: String?
    let merchant: String?
    let rawText: String
}

enum PaymentParseError: Error, Equatable {
    case noAmount
    case amountOutOfRange

    var message: String {
        switch self {
        case .noAmount: "没有识别到金额"
        case .amountOutOfRange: "金额超出可记录范围"
        }
    }
}

/// Rule-based parser for payment messages used by WeChat, Alipay and bank
/// card SMS / notification text. It never talks to a bank or a wallet app; it
/// only reads text the user pasted or handed over through Shortcuts.
enum FinFlowPaymentParser {
    private static let maxAmount = Decimal(10_000_000)

    static func parse(_ rawText: String) throws -> ParsedPayment {
        let text = rawText
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let channel = detectChannel(text)
        let kind = detectKind(text)
        let tail = detectTail(text)
        guard let amount = detectAmount(text) else {
            throw PaymentParseError.noAmount
        }
        guard amount > 0, amount <= maxAmount else {
            throw PaymentParseError.amountOutOfRange
        }
        return ParsedPayment(
            amount: amount,
            kind: kind,
            channel: channel,
            cardTail: tail,
            merchant: detectMerchant(text, channel: channel),
            rawText: text
        )
    }

    private static func detectChannel(_ text: String) -> PaymentChannel {
        if text.contains("微信") { return .wechat }
        if text.contains("支付宝") || text.uppercased().contains("ALIPAY") { return .alipay }
        if text.contains("银行") || text.contains("尾号") || text.contains("消费") || text.contains("支出") {
            return .bank
        }
        return .unknown
    }

    private static func detectKind(_ text: String) -> TransactionKind {
        let incomeWords = ["收款", "收入", "转入", "存入", "退款", "返现", "红包", "工资", "到账"]
        if incomeWords.contains(where: { text.contains($0) }) {
            return .income
        }
        return .expense
    }

    private static func detectTail(_ text: String) -> String? {
        let patterns = [
            "(?:尾号|末四位|卡号后四位|尾数为)\\s*([0-9]{4})(?![0-9])",
            "\\(([0-9]{4})\\)",
            "\\*{2,}\\s*([0-9]{4})(?![0-9])"
        ]
        for pattern in patterns {
            if let tail = firstGroup(in: text, pattern: pattern) {
                return tail
            }
        }
        return nil
    }

    private static func detectAmount(_ text: String) -> Decimal? {
        let candidates = [
            "(?:¥|￥|RMB|CNY)\\s*([0-9][0-9,]*(?:\\.[0-9]{1,2})?)",
            "([0-9][0-9,]*(?:\\.[0-9]{1,2})?)\\s*元",
            "(?:消费|支出|付款|支付|收款|收入|转入|存入|退款|金额|扣款)[^0-9]{0,8}([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"
        ]
        for pattern in candidates {
            if let raw = firstGroup(in: text, pattern: pattern) {
                let cleaned = raw.replacingOccurrences(of: ",", with: "")
                if let value = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")) {
                    return value
                }
            }
        }
        return nil
    }

    private static func detectMerchant(_ text: String, channel: PaymentChannel) -> String? {
        let patterns = [
            "(?:商户|收款方|交易对方|商户名称)[：:\\s]+([^，,。；;\\s]{1,24})",
            "在([^，,。；;\\s]{2,24}?)(?:消费|付款|支付)",
            "向([^，,。；;\\s]{2,24}?)(?:付款|支付|转账)"
        ]
        for pattern in patterns {
            if let value = firstGroup(in: text, pattern: pattern) {
                return value
            }
        }
        switch channel {
        case .wechat: return "微信支付"
        case .alipay: return "支付宝"
        case .bank: return "银行卡消费"
        case .unknown: return nil
        }
    }

    private static func firstGroup(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              match.numberOfRanges > 1,
              let matchRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[matchRange])
    }
}

// MARK: - Recording service

struct AutoRecordResult: Identifiable {
    let id = UUID()
    let summary: String
    let accountName: String
    let amount: Decimal
    let kind: TransactionKind
    let duplicated: Bool
}

enum AutoRecordError: Error {
    case notSignedIn
    case noMatchingAccount

    var message: String {
        switch self {
        case .notSignedIn: "请先登录后再自动记账"
        case .noMatchingAccount: "没有匹配的账户，请在自动记录设置中启用微信、支付宝或对应尾号的银行卡"
        }
    }
}

/// Writes parsed payments into the signed-in account's SwiftData store.
/// Matching order: recorded card tail → wallet type → default bank account.
/// A wallet account is created on demand so "微信/支付宝默认记录" works from
/// the first payment; duplicate submissions are suppressed by a fingerprint.
@MainActor
enum FinFlowAutoRecordService {
    static let processedKey = "finflow.autoRecord.processed"
    static let enabledKey = "finflow.autoRecord.enabled"

    static func record(text: String, in context: ModelContext) throws -> AutoRecordResult {
        let parsed = try FinFlowPaymentParser.parse(text)
        return try record(parsed, in: context)
    }

    static func record(_ parsed: ParsedPayment, in context: ModelContext) throws -> AutoRecordResult {
        let fingerprint = makeFingerprint(parsed)
        var processed = UserDefaults.standard.stringArray(forKey: processedKey) ?? []
        if processed.contains(fingerprint) {
            return AutoRecordResult(
                summary: "已跳过重复记录",
                accountName: "",
                amount: parsed.amount,
                kind: parsed.kind,
                duplicated: true
            )
        }

        let account = try resolveAccount(for: parsed, in: context)
        let category = resolveCategory(for: parsed, in: context)
        let note = parsed.merchant?.isEmpty == false ? parsed.merchant! : parsed.channel.title
        let transaction = Transaction(
            amount: parsed.amount,
            kind: parsed.kind,
            date: Date(),
            note: note,
            tags: ["自动记录", parsed.channel.title],
            account: account,
            category: category
        )
        context.insert(transaction)
        try context.save()

        processed.append(fingerprint)
        if processed.count > 300 {
            processed = Array(processed.suffix(300))
        }
        UserDefaults.standard.set(processed, forKey: processedKey)

        return AutoRecordResult(
            summary: "\(parsed.kind == .income ? "收入" : "支出") \(FinFlowFormat.money(parsed.amount)) · \(note)",
            accountName: account.name,
            amount: parsed.amount,
            kind: parsed.kind,
            duplicated: false
        )
    }

    /// Adds default WeChat Pay / Alipay accounts when they do not exist yet.
    static func ensureDefaultWallets(in context: ModelContext) {
        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        let specs: [(AccountType, String, String, String, String)] = [
            (.wechat, "微信支付", "message.fill", "#12BE63", "wechat"),
            (.alipay, "支付宝", "a.circle.fill", "#1F7CFF", "alipay")
        ]
        var changed = false
        for (type, name, icon, colorHex, themeID) in specs where !accounts.contains(where: { $0.type == type }) {
            let account = Account(
                name: name,
                type: type,
                initialBalance: 0,
                icon: icon,
                colorHex: colorHex,
                note: "",
                isDefaultAccount: false,
                cardThemeID: themeID
            )
            account.autoRecordEnabled = true
            context.insert(account)
            changed = true
        }
        if changed {
            try? context.save()
        }
    }

    private static func resolveAccount(for parsed: ParsedPayment, in context: ModelContext) throws -> Account {
        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []

        if let tail = parsed.cardTail {
            if let match = accounts.first(where: { account in
                account.type.isBankCardStyle
                    && (account.lastFourDigits ?? "").filter(\.isNumber).hasSuffix(tail)
                    && account.autoRecordEnabled != false
            }) {
                return match
            }
        }

        switch parsed.channel {
        case .wechat:
            if let existing = accounts.first(where: { $0.type == .wechat && $0.autoRecordEnabled != false }) {
                return existing
            }
            let account = makeWallet(type: .wechat, in: context)
            return account
        case .alipay:
            if let existing = accounts.first(where: { $0.type == .alipay && $0.autoRecordEnabled != false }) {
                return existing
            }
            let account = makeWallet(type: .alipay, in: context)
            return account
        case .bank:
            if let match = accounts.first(where: { account in
                account.type.isBankCardStyle && account.autoRecordEnabled != false && account.isDefaultAccount == true
            }) {
                return match
            }
            if let onlyBank = accounts.first(where: { $0.type.isBankCardStyle && $0.autoRecordEnabled != false }) {
                return onlyBank
            }
            throw AutoRecordError.noMatchingAccount
        case .unknown:
            if let any = accounts.first(where: { $0.autoRecordEnabled != false }) {
                return any
            }
            throw AutoRecordError.noMatchingAccount
        }
    }

    private static func makeWallet(type: AccountType, in context: ModelContext) -> Account {
        let isWeChat = type == .wechat
        let account = Account(
            name: isWeChat ? "微信支付" : "支付宝",
            type: type,
            initialBalance: 0,
            icon: isWeChat ? "message.fill" : "a.circle.fill",
            colorHex: isWeChat ? "#12BE63" : "#1F7CFF",
            note: "",
            isDefaultAccount: false,
            cardThemeID: isWeChat ? "wechat" : "alipay"
        )
        account.autoRecordEnabled = true
        context.insert(account)
        return account
    }

    private static func resolveCategory(for parsed: ParsedPayment, in context: ModelContext) -> Category? {
        let categories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
        let pool = categories.filter { $0.kind == parsed.kind }
        let text = parsed.rawText + " " + (parsed.merchant ?? "")
        let keywordMap: [(String, [String])] = [
            ("餐饮美食", ["餐", "饭", "咖啡", "奶茶", "外卖", "肯德基", "麦当劳", "星巴克", "食堂", "面馆"]),
            ("交通出行", ["地铁", "公交", "打车", "滴滴", "高铁", "火车", "机票", "加油", "停车", "出行"]),
            ("购物消费", ["淘宝", "天猫", "京东", "拼多多", "超市", "商场", "购物", "便利店"]),
            ("日常生活", ["水电", "燃气", "话费", "宽带", "物业", "快递"]),
            ("娱乐休闲", ["电影", "游戏", "视频", "音乐", "会员"]),
            ("医疗健康", ["医院", "药", "体检", "诊所"]),
            ("工资收入", ["工资", "薪资", "代发"]),
            ("退款", ["退款"])
        ]
        for (name, keywords) in keywordMap where keywords.contains(where: { text.contains($0) }) {
            if let match = pool.first(where: { $0.name.contains(name) || name.contains($0.name) }) {
                return match
            }
        }
        return pool.first(where: { $0.isDefault }) ?? pool.first
    }

    private static func makeFingerprint(_ parsed: ParsedPayment) -> String {
        let minute = Int(Date().timeIntervalSince1970 / 60)
        let amount = NSDecimalNumber(decimal: parsed.amount).stringValue
        return [
            parsed.channel.rawValue,
            parsed.cardTail ?? "-",
            parsed.kind.rawValue,
            amount,
            parsed.merchant ?? "-",
            String(minute)
        ].joined(separator: "|")
    }
}
