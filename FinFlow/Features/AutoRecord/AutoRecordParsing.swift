import CryptoKit
import Foundation
import SwiftData

// MARK: - Shared helpers

enum FinFlowRedaction {
    /// Masks long digit runs (full card numbers / account numbers) and card
    /// tails in free text while keeping amounts and merchant names readable.
    static func redact(_ text: String) -> String {
        var value = text.replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
        // Tail references such as 尾号1234 -> 尾号••••.
        value = replace(pattern: "(尾号|末四位|尾数为)(\\s*)([0-9]{4})(?![0-9])", in: value) { match in
            "\(match[1])\(match[2])••••"
        }
        // Long digit sequences (full card / account numbers).
        value = replace(pattern: "[0-9]{8,24}", in: value) { _ in "••••••••" }
        // 16-19 digit groups with spaces or dashes.
        value = replace(pattern: "(?:[0-9]{4}[ -]){3,4}[0-9]{1,4}", in: value) { _ in "••••••••" }
        if value.count > 600 {
            value = String(value.prefix(600)) + "…"
        }
        return value
    }

    static func replace(
        pattern: String,
        in text: String,
        transform: ([String]) -> String
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return text }
        let ns = text as NSString
        let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return text }
        var result = text
        for match in matches.reversed() {
            var groups: [String] = []
            for index in 0...match.numberOfRanges - 1 {
                let range = match.range(at: index)
                groups.append(range.location == NSNotFound ? "" : ns.substring(with: range))
            }
            if let swiftRange = Range(match.range, in: result) {
                result.replaceSubrange(swiftRange, with: transform(groups))
            }
        }
        return result
    }

    static func firstGroup(in text: String, pattern: String, group: Int = 1) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges > group,
              match.range(at: group).location != NSNotFound else {
            return nil
        }
        return ns.substring(with: match.range(at: group))
    }
}

enum FinFlowHashing {
    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func sha256Hex(_ text: String) -> String {
        sha256Hex(Data(text.utf8))
    }
}

// MARK: - Bank SMS parsing

struct ParserRuleSet: Codable, Equatable {
    var bankName: String
    var amountPatterns: [String]
    var balancePatterns: [String]
    var tailPatterns: [String]
    var timePatterns: [String]
    var merchantPatterns: [String]
    var incomeWords: [String]
    var expenseWords: [String]
    var version: Int
}

struct BankSMSParseResult {
    let amount: Decimal
    let kind: TransactionKind
    let occurredAt: Date
    let balance: Decimal?
    let tail: String?
    let merchant: String?
    let bankName: String
    let templateVersion: Int
    let rawRedacted: String
}

enum BankSMSParseError: Error, Equatable {
    case emptyText
    case amountMissing
    case amountOutOfRange

    var message: String {
        switch self {
        case .emptyText: "短信内容为空"
        case .amountMissing: "没有识别到交易金额"
        case .amountOutOfRange: "金额超出可记录范围"
        }
    }
}

protocol BankSMSParser {
    func parse(_ text: String, sender: String?, rules: [ParserRuleSet]) throws -> BankSMSParseResult
}

struct FinFlowBankSMSParser: BankSMSParser {
    static let maxAmount = Decimal(10_000_000)

    func parse(_ text: String, sender: String? = nil, rules: [ParserRuleSet]) throws -> BankSMSParseResult {
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { throw BankSMSParseError.emptyText }

        let selected = Self.selectRules(for: raw, sender: sender, rules: rules)
        let rules = selected ?? FinFlowParserTemplateDefaults.genericRules
        let bankName = selected?.bankName ?? Self.detectBankName(raw) ?? "银行短信"

        guard let amountRaw = Self.firstMatch(rules.amountPatterns + FinFlowParserTemplateDefaults.genericAmountPatterns, in: raw),
              let amount = Self.parseDecimal(amountRaw), amount > 0 else {
            throw BankSMSParseError.amountMissing
        }
        guard amount <= Self.maxAmount else { throw BankSMSParseError.amountOutOfRange }

        let balance = Self.firstMatch(rules.balancePatterns + FinFlowParserTemplateDefaults.genericBalancePatterns, in: raw)
            .flatMap(Self.parseDecimal)
        let tail = Self.firstMatch(rules.tailPatterns + FinFlowParserTemplateDefaults.genericTailPatterns, in: raw)
            .map { String($0.filter(\.isNumber).suffix(4)) }
            .flatMap { $0.isEmpty ? nil : $0 }
        let time = Self.parseDate(Self.firstMatch(rules.timePatterns, in: raw)) ?? Date()
        let income = rules.incomeWords.contains { raw.contains($0) }
        let merchant = Self.firstMatch(rules.merchantPatterns, in: raw)
        let kind: TransactionKind = income ? .income : .expense

        return BankSMSParseResult(
            amount: amount,
            kind: kind,
            occurredAt: time,
            balance: balance,
            tail: tail,
            merchant: merchant,
            bankName: bankName,
            templateVersion: rules.version,
            rawRedacted: FinFlowRedaction.redact(raw)
        )
    }

    static func parseDecimal(_ raw: String) -> Decimal? {
        let cleaned = raw.replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "，", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        return Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func firstMatch(_ patterns: [String], in text: String) -> String? {
        for pattern in patterns {
            if let value = FinFlowRedaction.firstGroup(in: text, pattern: pattern) {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
        }
        return nil
    }

    private static func selectRules(for text: String, sender: String?, rules: [ParserRuleSet]) -> ParserRuleSet? {
        let haystack = text + " " + (sender ?? "")
        if let exact = rules.first(where: { rule in
            let short = rule.bankName.replacingOccurrences(of: "中国", with: "")
            return haystack.contains(rule.bankName) || (short != "银行" && haystack.contains(short))
        }) {
            return exact
        }
        // Sender numbers (95555 etc.) are the most reliable hint when the
        // message itself does not print the bank name.
        let senderHints: [String: String] = [
            "95555": "招商银行",
            "95588": "工商银行",
            "95533": "建设银行",
            "95566": "中国银行",
            "95599": "农业银行",
            "95559": "交通银行",
            "95595": "光大银行",
            "95528": "浦发银行",
            "95561": "兴业银行",
            "95511": "平安银行",
            "95558": "中信银行",
            "95568": "民生银行",
            "95580": "邮储银行",
            "95508": "广发银行",
            "95577": "华夏银行"
        ]
        if let sender, let bank = senderHints[sender], let matched = rules.first(where: { $0.bankName == bank || bank.contains($0.bankName) }) {
            return matched
        }
        return rules.first
    }

    private static func detectBankName(_ text: String) -> String? {
        FinFlowParserTemplateDefaults.builtInRules
            .map(\.bankName)
            .first { bank in
                guard bank != "通用银行" else { return false }
                let short = bank.replacingOccurrences(of: "中国", with: "")
                return text.contains(bank) || (short != "银行" && text.contains(short))
            }
    }

    private static func parseDate(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let normalized = raw
            .replacingOccurrences(of: "年", with: "-")
            .replacingOccurrences(of: "月", with: "-")
            .replacingOccurrences(of: "日", with: " ")
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm:ss", "yyyy/MM/dd HH:mm", "yyyyMMddHHmmss"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
            formatter.dateFormat = format
            if let date = formatter.date(from: normalized) { return date }
        }
        return nil
    }

}

enum FinFlowParserTemplateDefaults {
    static let parserVersion = "2.0"

    static let genericAmountPatterns = [
        "(?:消费|支出|付款|扣除|扣款|交易金额|金额|人民币|RMB|CNY|¥|￥)[^0-9]{0,8}([0-9][0-9,]*(?:\\.[0-9]{1,2})?)",
        "([0-9][0-9,]*(?:\\.[0-9]{1,2})?)\\s*元"
    ]
    static let genericBalancePatterns = [
        "(?:余额|可用余额|账户余额)[^0-9]{0,6}([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"
    ]
    static let genericTailPatterns = [
        "(?:尾号|末四位|尾数为)\\s*([0-9]{4})(?![0-9])",
        "\\(([0-9]{4})\\)",
        "\\*{2,}\\s*([0-9]{4})(?![0-9])"
    ]

    static let genericRules = ParserRuleSet(
        bankName: "通用银行",
        amountPatterns: [],
        balancePatterns: [],
        tailPatterns: [],
        timePatterns: ["([0-9]{4}[-/][0-9]{1,2}[-/][0-9]{1,2}\\s+[0-9]{1,2}:[0-9]{2}(?::[0-9]{2})?)"],
        merchantPatterns: ["(?:商户|交易对方|商户名称)[：:\\s]+([^，,。；;\\s]{1,24})", "在([^，,。；;\\s]{2,24}?)(?:消费|付款|支付)"],
        incomeWords: ["收入", "转入", "存入", "入账", "退款", "返现", "收款"],
        expenseWords: ["消费", "支出", "扣款", "转出", "付款"],
        version: 2
    )

    static let builtInRules: [ParserRuleSet] = [
        ParserRuleSet(
            bankName: "招商银行",
            amountPatterns: ["(?:消费|支出|付款|交易金额|金额)[^0-9]{0,8}(?:人民币|RMB|CNY|¥|￥)?\\s*([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"],
            balancePatterns: ["(?:余额|可用余额)[^0-9]{0,6}([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"],
            tailPatterns: genericTailPatterns,
            timePatterns: genericRules.timePatterns,
            merchantPatterns: ["(?:商户|交易对方)[：:\\s]+([^，,。；;\\s]{1,24})", "在([^，,。；;\\s]{2,24}?)(?:消费|付款|支付)"],
            incomeWords: genericRules.incomeWords,
            expenseWords: genericRules.expenseWords,
            version: 2
        ),
        ParserRuleSet(
            bankName: "工商银行",
            amountPatterns: ["(?:支出|消费|转账|付款|金额)[^0-9]{0,8}(?:人民币|RMB|CNY|¥|￥)?\\s*([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"],
            balancePatterns: ["(?:余额|可用余额)[^0-9]{0,6}([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"],
            tailPatterns: genericTailPatterns,
            timePatterns: genericRules.timePatterns,
            merchantPatterns: genericRules.merchantPatterns,
            incomeWords: genericRules.incomeWords,
            expenseWords: genericRules.expenseWords,
            version: 2
        ),
        ParserRuleSet(
            bankName: "建设银行",
            amountPatterns: ["(?:支出|消费|付款|金额)[^0-9]{0,8}(?:人民币|RMB|CNY|¥|￥)?\\s*([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"],
            balancePatterns: ["(?:余额|可用余额)[^0-9]{0,6}([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"],
            tailPatterns: genericTailPatterns,
            timePatterns: genericRules.timePatterns,
            merchantPatterns: genericRules.merchantPatterns,
            incomeWords: genericRules.incomeWords,
            expenseWords: genericRules.expenseWords,
            version: 2
        ),
        ParserRuleSet(
            bankName: "中国银行",
            amountPatterns: ["(?:支出|消费|付款|交易金额|金额)[^0-9]{0,8}(?:人民币|RMB|CNY|¥|￥)?\\s*([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"],
            balancePatterns: ["(?:余额|可用余额)[^0-9]{0,6}([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"],
            tailPatterns: genericTailPatterns,
            timePatterns: genericRules.timePatterns,
            merchantPatterns: genericRules.merchantPatterns,
            incomeWords: genericRules.incomeWords,
            expenseWords: genericRules.expenseWords,
            version: 2
        ),
        ParserRuleSet(
            bankName: "农业银行",
            amountPatterns: ["(?:支出|消费|付款|金额)[^0-9]{0,8}(?:人民币|RMB|CNY|¥|￥)?\\s*([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"],
            balancePatterns: ["(?:余额|可用余额)[^0-9]{0,6}([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"],
            tailPatterns: genericTailPatterns,
            timePatterns: genericRules.timePatterns,
            merchantPatterns: genericRules.merchantPatterns,
            incomeWords: genericRules.incomeWords,
            expenseWords: genericRules.expenseWords,
            version: 2
        ),
        genericRules
    ]

    static func seedTemplatesIfNeeded(in context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<ParserTemplate>())) ?? 0
        guard existing == 0 else { return }
        let encoder = JSONEncoder()
        for rule in builtInRules {
            guard let data = try? encoder.encode(rule), let json = String(data: data, encoding: .utf8) else { continue }
            context.insert(
                ParserTemplate(
                    bankName: rule.bankName,
                    version: rule.version,
                    regexRules: json,
                    enabled: true,
                    builtIn: true
                )
            )
        }
        try? context.save()
    }

    static func loadRules(from templates: [ParserTemplate]) -> [ParserRuleSet] {
        let decoder = JSONDecoder()
        var rules: [ParserRuleSet] = []
        for template in templates where template.enabled {
            guard let data = template.regexRules.data(using: .utf8),
                  let decoded = try? decoder.decode(ParserRuleSet.self, from: data) else { continue }
            rules.append(decoded)
        }
        return rules.isEmpty ? builtInRules : rules
    }
}

// MARK: - Bill file parsing

struct BillTransactionRow: Identifiable, Equatable {
    let id = UUID()
    let occurredAt: Date
    let amount: Decimal
    let kind: TransactionKind
    let merchant: String
    let item: String
    let externalId: String?
    let paymentMethod: String?
    let statusText: String?
    let rawLine: String
    let weakKey: String

    var displayMerchant: String {
        let trimmed = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        let trimmedItem = item.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedItem.isEmpty ? "未命名交易" : trimmedItem
    }
}

struct BillParseFailure: Identifiable, Equatable {
    let id = UUID()
    let lineNumber: Int
    let reason: String
    let rawPreview: String
}

struct BillParseResult {
    let source: FinFlowImportSource
    let rows: [BillTransactionRow]
    let failures: [BillParseFailure]
    let encodingName: String
    let fileHash: String
    let parserVersion: String
}

enum BillParseError: Error {
    case unsupportedEncoding
    case headerNotFound
    case emptyFile
    case accountRequired

    var message: String {
        switch self {
        case .unsupportedEncoding: "无法识别账单文件编码，请使用 UTF-8 或 GBK 导出的 CSV"
        case .headerNotFound: "找不到账单表头，可能不是微信或支付宝导出的账单 CSV"
        case .emptyFile: "账单文件是空的"
        case .accountRequired: "请先选择账单要导入到的账户"
        }
    }
}

protocol BillFileParser {
    func parse(data: Data, source: FinFlowImportSource) throws -> BillParseResult
}

struct FinFlowBillFileParser: BillFileParser {
    static let parserVersion = "2.0"

    func parse(data: Data, source: FinFlowImportSource) throws -> BillParseResult {
        guard !data.isEmpty else { throw BillParseError.emptyFile }
        guard let decoded = Self.decode(data) else { throw BillParseError.unsupportedEncoding }
        let lines = Self.csvLines(decoded.text)
        guard let headerIndex = Self.findHeaderIndex(in: lines) else { throw BillParseError.headerNotFound }
        let headers = Self.parseCSVLine(lines[headerIndex]).map { Self.normalizeHeader($0) }
        let columns = Self.columnMap(headers)

        var rows: [BillTransactionRow] = []
        var failures: [BillParseFailure] = []
        for index in (headerIndex + 1)..<lines.count {
            let line = lines[index].trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("---") || line.hasPrefix("#") { continue }
            let fields = Self.parseCSVLine(line)
            if fields.allSatisfy({ $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) { continue }
            guard let timeRaw = Self.value(fields, columns["time"]),
                  let occurredAt = Self.parseDate(timeRaw) else {
                failures.append(BillParseFailure(lineNumber: index + 1, reason: "交易时间格式无法识别", rawPreview: Self.preview(line)))
                continue
            }
            guard let amountRaw = Self.value(fields, columns["amount"]),
                  let amount = Self.parseAmount(amountRaw), amount > 0 else {
                failures.append(BillParseFailure(lineNumber: index + 1, reason: "金额无法识别", rawPreview: Self.preview(line)))
                continue
            }
            let directionRaw = Self.value(fields, columns["direction"]) ?? ""
            let direction: TransactionKind?
            if directionRaw.contains("支出") || directionRaw.contains("支") {
                direction = .expense
            } else if directionRaw.contains("收入") || directionRaw.contains("收") {
                direction = .income
            } else if directionRaw.contains("不计收支") || directionRaw.isEmpty {
                direction = nil
            } else {
                direction = nil
            }
            guard let kind = direction else {
                failures.append(BillParseFailure(lineNumber: index + 1, reason: "收支方向为空或为不计收支", rawPreview: Self.preview(line)))
                continue
            }
            let statusText = Self.value(fields, columns["status"])
            if let statusText, statusText.contains("关闭") || statusText.contains("失败") {
                failures.append(BillParseFailure(lineNumber: index + 1, reason: "交易状态为\(statusText)", rawPreview: Self.preview(line)))
                continue
            }
            let merchant = Self.value(fields, columns["counterparty"]) ?? ""
            let item = Self.value(fields, columns["item"]) ?? ""
            let orderID = Self.value(fields, columns["orderId"]).flatMap { $0.isEmpty ? nil : $0 }
            let payment = Self.value(fields, columns["payment"])
            let weakKey = [
                source.rawValue,
                Self.isoKey(occurredAt),
                NSDecimalNumber(decimal: amount).stringValue,
                kind.rawValue,
                merchant,
                payment ?? ""
            ].joined(separator: "|")
            rows.append(
                BillTransactionRow(
                    occurredAt: occurredAt,
                    amount: amount,
                    kind: kind,
                    merchant: merchant,
                    item: item,
                    externalId: orderID,
                    paymentMethod: payment,
                    statusText: statusText,
                    rawLine: Self.preview(line),
                    weakKey: weakKey
                )
            )
        }
        return BillParseResult(
            source: source,
            rows: rows,
            failures: failures,
            encodingName: decoded.encoding,
            fileHash: FinFlowHashing.sha256Hex(data),
            parserVersion: Self.parserVersion
        )
    }

    // MARK: Decoding

    static func decode(_ data: Data) -> (text: String, encoding: String)? {
        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            if let text = String(data: data.dropFirst(3), encoding: .utf8) {
                return (text, "UTF-8 BOM")
            }
        }
        if data.starts(with: [0xFF, 0xFE]) {
            if let text = String(data: data, encoding: .utf16LittleEndian) {
                return (text, "UTF-16 LE")
            }
        }
        if data.starts(with: [0xFE, 0xFF]) {
            if let text = String(data: data, encoding: .utf16BigEndian) {
                return (text, "UTF-16 BE")
            }
        }
        if let text = String(data: data, encoding: .utf8) {
            return (text, "UTF-8")
        }
        let gbEncoding = String.Encoding(
            rawValue: CFStringConvertEncodingToNSStringEncoding(
                CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
            )
        )
        if let text = String(data: data, encoding: gbEncoding) {
            return (text, "GB18030")
        }
        return nil
    }

    // MARK: CSV

    static func csvLines(_ text: String) -> [String] {
        var lines: [String] = []
        var current = ""
        var inQuotes = false
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            if character == "\"" {
                let next = text.index(after: index)
                if inQuotes, next < text.endIndex, text[next] == "\"" {
                    current.append("\"")
                    index = next
                } else {
                    inQuotes.toggle()
                }
                current.append(character)
            } else if (character == "\n" || character == "\r") && !inQuotes {
                if !current.isEmpty {
                    lines.append(current)
                    current = ""
                }
            } else {
                current.append(character)
            }
            index = text.index(after: index)
        }
        if !current.isEmpty { lines.append(current) }
        return lines
    }

    static func parseCSVLine(_ line: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        var index = line.startIndex
        while index < line.endIndex {
            let character = line[index]
            if character == "\"" {
                let next = line.index(after: index)
                if inQuotes, next < line.endIndex, line[next] == "\"" {
                    current.append("\"")
                    index = next
                } else {
                    inQuotes.toggle()
                }
            } else if character == "," && !inQuotes {
                fields.append(current)
                current = ""
            } else {
                current.append(character)
            }
            index = line.index(after: index)
        }
        fields.append(current)
        return fields
    }

    static func normalizeHeader(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "（", with: "(")
            .replacingOccurrences(of: "）", with: ")")
    }

    static func findHeaderIndex(in lines: [String]) -> Int? {
        for (index, line) in lines.prefix(60).enumerated() {
            let fields = parseCSVLine(line).map(normalizeHeader)
            let hasTime = fields.contains { $0.contains("交易时间") || $0.contains("付款时间") || $0.contains("创建时间") }
            let hasAmount = fields.contains { $0.contains("金额") }
            if hasTime && hasAmount { return index }
        }
        return nil
    }

    static func columnMap(_ headers: [String]) -> [String: Int] {
        var map: [String: Int] = [:]
        for (index, header) in headers.enumerated() {
            if map["time"] == nil, header.contains("交易时间") || header.contains("付款时间") || header.contains("交易创建时间") {
                map["time"] = index
            } else if map["amount"] == nil, header.contains("金额") {
                map["amount"] = index
            } else if map["direction"] == nil, header == "收/支" || header == "收支" || header.contains("收/支") {
                map["direction"] = index
            } else if map["counterparty"] == nil, header.contains("交易对方") || header == "对方" {
                map["counterparty"] = index
            } else if map["item"] == nil, header.contains("商品") {
                map["item"] = index
            } else if map["payment"] == nil, header.contains("支付方式") || header.contains("付款方式") || header.contains("收/付款方式") {
                map["payment"] = index
            } else if map["status"] == nil, header.contains("状态") {
                map["status"] = index
            } else if map["orderId"] == nil, header.contains("交易单号") || header.contains("交易订单号") || header.contains("交易号") || header == "订单号" {
                map["orderId"] = index
            } else if map["type"] == nil, header.contains("交易类型") || header.contains("交易分类") {
                map["type"] = index
            }
        }
        return map
    }

    static func value(_ fields: [String], _ index: Int?) -> String? {
        guard let index, index < fields.count else { return nil }
        return fields[index].trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
    }

    static func parseAmount(_ raw: String) -> Decimal? {
        let cleaned = raw
            .replacingOccurrences(of: "¥", with: "")
            .replacingOccurrences(of: "￥", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "元", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "+", with: "")
        guard !cleaned.isEmpty else { return nil }
        return Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func parseDate(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for format in [
            "yyyy-MM-dd HH:mm:ss", "yyyy/MM/dd HH:mm:ss",
            "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm",
            "yyyy-MM-dd", "yyyy/M/d HH:mm:ss"
        ] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = .current
            formatter.dateFormat = format
            if let date = formatter.date(from: trimmed) { return date }
        }
        return nil
    }

    static func isoKey(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = .current
        return formatter.string(from: date)
    }

    static func preview(_ line: String) -> String {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count > 160 ? String(trimmed.prefix(160)) + "…" : trimmed
    }
}

// MARK: - Order screenshot OCR text parsing

struct OrderParseResult {
    let amount: Decimal
    let kind: TransactionKind
    let merchant: String?
    let occurredAt: Date
    let paymentMethod: String?
    let tail: String?
    let rawRedacted: String
    let sourceApp: String?
}

enum OrderParseError: Error, Equatable {
    case amountMissing
    case amountOutOfRange
    case emptyText

    var message: String {
        switch self {
        case .amountMissing: "截图中没有识别到支付金额"
        case .amountOutOfRange: "金额超出可记录范围"
        case .emptyText: "截图没有识别到文字"
        }
    }
}

/// Pure text parser for OCR output from payment result screens. Kept separate
/// from Vision so it can be unit tested without a device camera/OCR pass.
enum FinFlowOrderTextParser {
    static func parse(_ rawText: String, sourceApp: String? = nil) throws -> OrderParseResult {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw OrderParseError.emptyText }

        let amountPatterns = [
            "(?:实付|实际支付|合计|总计|付款金额|支付金额|订单金额|应付|已付款|¥|￥|RMB|CNY)[^0-9]{0,10}([0-9][0-9,]*(?:\\.[0-9]{1,2})?)",
            "([0-9][0-9,]*(?:\\.[0-9]{1,2})?)\\s*元"
        ]
        guard let amountRaw = amountPatterns.compactMap({ FinFlowRedaction.firstGroup(in: text, pattern: $0) }).first,
              let amount = FinFlowBankSMSParser.parseDecimal(amountRaw) else {
            throw OrderParseError.amountMissing
        }
        guard amount > 0, amount <= FinFlowBankSMSParser.maxAmount else { throw OrderParseError.amountOutOfRange }

        let paymentMethod = detectPaymentMethod(text)
        let tail = detectTail(text)
        let key = text.lowercased()
        let kind: TransactionKind = (key.contains("退款") || key.contains("收款成功") || key.contains("已收款")) ? .income : .expense
        let merchant = detectMerchant(text)
        let time = detectTime(text) ?? Date()

        return OrderParseResult(
            amount: amount,
            kind: kind,
            merchant: merchant,
            occurredAt: time,
            paymentMethod: paymentMethod,
            tail: tail,
            rawRedacted: FinFlowRedaction.redact(text),
            sourceApp: sourceApp ?? (text.contains("支付宝") ? "支付宝" : (text.contains("微信") ? "微信" : nil))
        )
    }

    private static func detectPaymentMethod(_ text: String) -> String? {
        if text.contains("微信") { return "微信支付" }
        if text.contains("支付宝") { return "支付宝" }
        if text.contains("银行卡") || text.contains("储蓄卡") || text.contains("信用卡") { return "银行卡" }
        if text.contains("零钱") { return "微信零钱" }
        if text.contains("余额宝") { return "支付宝余额宝" }
        return nil
    }

    private static func detectTail(_ text: String) -> String? {
        for pattern in FinFlowParserTemplateDefaults.genericTailPatterns {
            if let value = FinFlowRedaction.firstGroup(in: text, pattern: pattern) {
                let digits = String(value.filter(\.isNumber).suffix(4))
                if digits.count == 4 { return digits }
            }
        }
        return nil
    }

    private static func detectMerchant(_ text: String) -> String? {
        let patterns = [
            "(?:收款方|商户名称|商户|商家|交易对方)[：:\\s]*([^\\n，,。；;]{1,30})",
            "付款给\\s*([^\\n，,。；;]{1,30})",
            "向\\s*([^\\n，,。；;]{2,30})\\s*付款"
        ]
        for pattern in patterns {
            if let value = FinFlowRedaction.firstGroup(in: text, pattern: pattern) {
                let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleaned.isEmpty, !cleaned.allSatisfy({ $0.isNumber || $0.isPunctuation }) {
                    return cleaned
                }
            }
        }
        let ignored: Set<String> = [
            "支付成功", "付款成功", "交易成功", "账单详情", "微信支付", "支付宝",
            "完成", "返回", "全部账单", "查看账单", "支付凭证", "交易单号", "商户单号"
        ]
        for line in text.components(separatedBy: .newlines) {
            let candidate = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard candidate.count >= 2, candidate.count <= 30 else { continue }
            if ignored.contains(candidate) { continue }
            if candidate.allSatisfy({ $0.isNumber || $0.isPunctuation || $0.isWhitespace }) { continue }
            if candidate.contains("¥") || candidate.contains("￥") { continue }
            if candidate.range(of: "^[0-9]", options: .regularExpression) != nil { continue }
            if candidate.range(of: "[\\u4e00-\\u9fa5A-Za-z]{2,}", options: .regularExpression) != nil {
                return candidate
            }
        }
        return nil
    }

    private static func detectTime(_ text: String) -> Date? {
        let pattern = "([0-9]{4}[-/年][0-9]{1,2}[-/月][0-9]{1,2}日?\\s+[0-9]{1,2}:[0-9]{2}(?::[0-9]{2})?)"
        guard let raw = FinFlowRedaction.firstGroup(in: text, pattern: pattern) else { return nil }
        let normalized = raw
            .replacingOccurrences(of: "年", with: "-")
            .replacingOccurrences(of: "月", with: "-")
            .replacingOccurrences(of: "日", with: " ")
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm:ss", "yyyy/MM/dd HH:mm"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = .current
            formatter.dateFormat = format
            if let date = formatter.date(from: normalized) { return date }
        }
        return nil
    }
}
