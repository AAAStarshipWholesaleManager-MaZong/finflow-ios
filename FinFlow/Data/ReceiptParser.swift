import Foundation

/// A lightweight, on-device draft extracted from a receipt photo or live
/// camera text. It only seeds the existing add-entry form; the user still
/// confirms the save, so recognition can never silently change the ledger.
struct ReceiptDraft: Equatable {
    let amount: Decimal
    let date: Date
    let note: String
    let suggestedCategoryName: String
    let kind: TransactionKind

    init(
        amount: Decimal,
        date: Date,
        note: String,
        suggestedCategoryName: String,
        kind: TransactionKind = .expense
    ) {
        self.amount = amount
        self.date = date
        self.note = note
        self.suggestedCategoryName = suggestedCategoryName
        self.kind = kind
    }
}

/// Heuristic parser for Chinese/English receipt text recognised by Vision.
/// It is deliberately small and deterministic, with no network calls.
enum ReceiptParser {
    // Ordered from the most specific total labels to the least specific.
    private static let amountLabels = [
        "实付", "合计", "总计", "应付", "金额", "支付", "消费", "收款", "小计"
    ]

    private static let categoryKeywords: [(category: String, keywords: [String])] = [
        ("餐饮美食", ["餐厅", "饭店", "食堂", "火锅", "咖啡", "奶茶", "饮料", "午餐", "晚餐", "早餐", "外卖", "餐", "饭", "面包", "蛋糕"]),
        ("交通出行", ["地铁", "公交", "滴滴", "打车", "出租", "高铁", "火车", "机票", "加油", "停车", "交通"]),
        ("住房缴费", ["房租", "租金", "物业", "水费", "电费", "燃气", "宽带", "缴费"]),
        ("医疗健康", ["医院", "药房", "药店", "诊所", "门诊", "体检", "医疗", "药品"]),
        ("教育学习", ["书店", "课程", "培训", "学费", "文具", "教育"]),
        ("数码电子", ["数码", "电脑", "手机", "耳机", "电器", "电子"]),
        ("旅游旅行", ["酒店", "民宿", "景区", "门票", "旅游", "旅行"]),
        ("娱乐休闲", ["电影", "游戏", "KTV", "娱乐", "演出", "会员", "健身"]),
        ("人情往来", ["礼品", "红包", "请客", "鲜花", "礼物"]),
        ("购物消费", ["超市", "商场", "购物", "服饰", "衣服", "鞋", "淘宝", "京东", "百货"]),
        ("日常生活", ["便利店", "日用", "理发", "洗衣", "家政", "水果", "生鲜", "杂货"])
    ]

    private static let ignoredMerchantKeywords = [
        "欢迎光临", "谢谢惠顾", "谢谢", "小票", "收据", "发票", "销售单", "结账单",
        "消费明细", "商户存根", "客户联", "交易凭条", "收款凭证", "电子发票"
    ]

    static func parse(
        lines: [String],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> ReceiptDraft? {
        let cleaned = lines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard let amount = extractAmount(from: cleaned) else { return nil }

        let date = extractDate(from: cleaned, now: now, calendar: calendar) ?? now
        let note = extractMerchant(from: cleaned) ?? "小票消费"
        let category = guessCategory(from: cleaned)

        return ReceiptDraft(
            amount: amount,
            date: date,
            note: note,
            suggestedCategoryName: category,
            kind: .expense
        )
    }

    // MARK: Amount

    private static func extractAmount(from lines: [String]) -> Decimal? {
        let text = lines.joined(separator: "\n")
            .replacingOccurrences(of: "，", with: ",")
            .replacingOccurrences(of: "￥", with: "¥")

        for label in amountLabels {
            let pattern = "\(label)\\s*[:：]?\\s*[¥]?\\s*([0-9][0-9,]*(?:\\.[0-9]{1,2})?)"
            if let captures = firstMatch(in: text, pattern: pattern),
               let value = decimal(from: captures[1]), value > 0, value < 10_000_000 {
                return value
            }
        }

        // OCR sometimes puts the label and the value on adjacent lines. Look
        // for the largest decimal amount on lines that are not dates or IDs.
        var candidates: [Decimal] = []
        let numericPattern = "(?<![0-9.])([0-9]{1,7}(?:\\.[0-9]{1,2})?)(?![0-9.])"
        for line in lines {
            let lower = line.lowercased()
            if lower.contains("日期") || lower.contains("时间") || lower.contains("电话")
                || lower.contains("手机") || lower.contains("单号") || lower.contains("卡号")
                || lower.contains("会员") || lower.contains("no.") {
                continue
            }
            if firstMatch(in: line, pattern: "\\d{4}\\s*[年\\-/.]\\s*\\d{1,2}") != nil {
                continue
            }
            for captures in allMatches(in: line, pattern: numericPattern) {
                if let value = decimal(from: captures[1]), value > 0, value < 1_000_000 {
                    candidates.append(value)
                }
            }
        }
        return candidates.max()
    }

    private static func decimal(from raw: String) -> Decimal? {
        let value = raw.replacingOccurrences(of: ",", with: "")
        guard !value.isEmpty else { return nil }
        return Decimal(string: value, locale: Locale(identifier: "en_US_POSIX"))
    }

    // MARK: Date

    private static func extractDate(
        from lines: [String],
        now: Date,
        calendar: Calendar
    ) -> Date? {
        let text = lines.joined(separator: "\n")

        if let captures = firstMatch(
            in: text,
            pattern: "((?:19|20)\\d{2})\\s*[年\\-/.]\\s*(\\d{1,2})\\s*[月\\-/.]\\s*(\\d{1,2})\\s*日?"
        ),
           let year = Int(captures[1]), let month = Int(captures[2]), let day = Int(captures[3]),
           let date = makeDate(year: year, month: month, day: day, calendar: calendar) {
            return date
        }

        if let captures = firstMatch(in: text, pattern: "(\\d{1,2})\\s*月\\s*(\\d{1,2})\\s*日"),
           let month = Int(captures[1]), let day = Int(captures[2]) {
            let currentYear = calendar.component(.year, from: now)
            if let date = makeDate(year: currentYear, month: month, day: day, calendar: calendar) {
                // A December receipt read in January belongs to the previous year.
                if date > calendar.date(byAdding: .day, value: 1, to: now) ?? now,
                   let previousYear = makeDate(year: currentYear - 1, month: month, day: day, calendar: calendar) {
                    return previousYear
                }
                return date
            }
        }

        if let captures = firstMatch(
            in: text,
            pattern: "(?<![0-9.])(\\d{1,2})[/-](\\d{1,2})(?![0-9.])"
        ),
           let month = Int(captures[1]), let day = Int(captures[2]),
           let date = makeDate(
                year: calendar.component(.year, from: now),
                month: month,
                day: day,
                calendar: calendar
           ) {
            return min(date, now)
        }

        return nil
    }

    private static func makeDate(
        year: Int,
        month: Int,
        day: Int,
        calendar: Calendar
    ) -> Date? {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 12
        components.minute = 0
        components.second = 0
        guard let date = calendar.date(from: components) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == year, check.month == month, check.day == day else { return nil }
        return date
    }

    // MARK: Merchant

    private static func extractMerchant(from lines: [String]) -> String? {
        for line in lines {
            let lower = line.lowercased()
            if lower.contains("日期") || lower.contains("时间") || lower.contains("电话")
                || lower.contains("手机") || lower.contains("单号") || lower.contains("发票")
                || lower.contains("收据") || lower.contains("小票") {
                continue
            }
            if ignoredMerchantKeywords.contains(where: { line.contains($0) }) { continue }

            let hasLetter = line.unicodeScalars.contains { CharacterSet.letters.contains($0) }
            let hasCurrencyOrDate = line.contains("¥") || line.contains("￥")
                || firstMatch(in: line, pattern: "\\d{4}\\s*[年\\-/.]\\s*\\d{1,2}") != nil
            guard hasLetter, !hasCurrencyOrDate else { continue }

            let trimmed = line.trimmingCharacters(in: CharacterSet(charactersIn: " :：-—"))
            guard trimmed.count >= 2, trimmed.count <= 24 else { continue }
            return trimmed
        }
        return nil
    }

    // MARK: Category

    private static func guessCategory(from lines: [String]) -> String {
        if let first = lines.first, let category = category(in: first) {
            return category
        }
        return category(in: lines.joined(separator: " ")) ?? "其他支出"
    }

    private static func category(in text: String) -> String? {
        let lowercased = text.lowercased()
        for rule in categoryKeywords {
            if rule.keywords.contains(where: { lowercased.contains($0.lowercased()) }) {
                return rule.category
            }
        }
        return nil
    }

    // MARK: Regex helpers

    private static func firstMatch(in text: String, pattern: String) -> [String]? {
        allMatches(in: text, pattern: pattern).first
    }

    private static func allMatches(in text: String, pattern: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return []
        }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, options: [], range: range).map { match in
            (0..<match.numberOfRanges).map { index in
                guard let range = Range(match.range(at: index), in: text) else { return "" }
                return String(text[range])
            }
        }
    }
}
