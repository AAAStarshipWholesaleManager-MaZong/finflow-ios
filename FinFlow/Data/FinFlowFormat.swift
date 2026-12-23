import Foundation

enum FinFlowFormat {
    private static let cnyFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.currencyCode = "CNY"
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        return formatter
    }()

    private static let topBarDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEE"
        return formatter
    }()

    private static let shortDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter
    }()

    private static let longDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        return formatter
    }()

    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "EEE"
        return formatter
    }()

    private static let axisDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M/d"
        return formatter
    }()

    private static let dayTitleFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEE"
        return formatter
    }()

    static func money(_ amount: Decimal, currencyCode: String = "CNY", masked: Bool = false) -> String {
        if masked { return "••••••" }

        if currencyCode == "CNY" {
            return cnyFormatter.string(from: NSDecimalNumber(decimal: amount)) ?? "¥0.00"
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.currencyCode = currencyCode
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSDecimalNumber(decimal: amount)) ?? amount.description
    }

    static func percent(_ rate: Double, fractionDigits: Int = 1) -> String {
        String(format: "%.\(fractionDigits)f%%", rate * 100)
    }

    static func topBarDate(_ date: Date) -> String {
        topBarDateFormatter.string(from: date)
    }

    static func monthTitle(_ date: Date, calendar: Calendar = .current) -> String {
        "\(calendar.component(.month, from: date))月"
    }

    static func monthYearTitle(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month], from: date)
        return "\(components.year ?? 0)年\(components.month ?? 0)月"
    }

    static func relativeDay(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "今天" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "昨天"
        }
        return shortDayFormatter.string(from: date)
    }

    static func longDate(_ date: Date) -> String {
        longDateFormatter.string(from: date)
    }

    static func weekday(_ date: Date) -> String {
        weekdayFormatter.string(from: date)
    }

    static func axisLabel(for date: Date, range: TrendRange) -> String {
        switch range {
        case .sevenDays: weekday(date)
        case .thirtyDays, .month: axisDayFormatter.string(from: date)
        }
    }

    static func dayTitle(_ date: Date) -> String {
        dayTitleFormatter.string(from: date)
    }

    static func greeting(for date: Date = .now, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 0..<5: "夜深了"
        case 5..<12: "早上好"
        case 12..<18: "下午好"
        default: "晚上好"
        }
    }

    static func sanitizeAmountInput(_ input: String) -> String {
        var result = ""
        var hasSeparator = false
        var fractionalDigits = 0
        var integerDigits = 0

        for character in input {
            if character.isNumber {
                if hasSeparator {
                    guard fractionalDigits < 2 else { continue }
                    fractionalDigits += 1
                } else {
                    guard integerDigits < 9 else { continue }
                    integerDigits += 1
                }
                result.append(character)
            } else if (character == "." || character == "," || character == "。") && !hasSeparator {
                if result.isEmpty { result = "0" }
                hasSeparator = true
                result.append(".")
            }
        }
        return result
    }

    static func parseAmount(_ text: String) -> Decimal? {
        let normalised = text.replacingOccurrences(of: ",", with: ".")
        guard !normalised.isEmpty, normalised != "." else { return nil }
        return Decimal(string: normalised, locale: Locale(identifier: "en_US_POSIX"))
    }
}
