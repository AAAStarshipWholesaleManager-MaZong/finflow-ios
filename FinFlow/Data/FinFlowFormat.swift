import Foundation

enum FinFlowFormat {
    private static var activeLocale: Locale { FinFlowLanguage.activeLocale }

    private static func dateFormatter(template: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = activeLocale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }

    private static func moneyFormatter(currencyCode: String) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = activeLocale
        formatter.currencyCode = currencyCode
        if currencyCode == "CNY" {
            formatter.currencySymbol = "¥"
        }
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        return formatter
    }

    static func money(_ amount: Decimal, currencyCode: String = "CNY", masked: Bool = false) -> String {
        if masked { return "••••••" }
        let formatter = moneyFormatter(currencyCode: currencyCode)
        let fallback = currencyCode == "CNY" ? "¥0.00" : amount.description
        return formatter.string(from: NSDecimalNumber(decimal: amount)) ?? fallback
    }

    static func percent(_ rate: Double, fractionDigits: Int = 1) -> String {
        let formatter = NumberFormatter()
        formatter.locale = activeLocale
        formatter.numberStyle = .percent
        formatter.minimumFractionDigits = fractionDigits
        formatter.maximumFractionDigits = fractionDigits
        return formatter.string(from: NSNumber(value: rate))
            ?? String(format: "%.\(fractionDigits)f%%", rate * 100)
    }

    static func topBarDate(_ date: Date) -> String {
        dateFormatter(template: "MMMdEEE").string(from: date)
    }

    static func monthTitle(_ date: Date, calendar: Calendar = .current) -> String {
        dateFormatter(template: "MMM").string(from: date)
    }

    static func monthYearTitle(_ date: Date, calendar: Calendar = .current) -> String {
        dateFormatter(template: "yMMM").string(from: date)
    }

    static func relativeDay(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return L10n.string("今天") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return L10n.string("昨天")
        }
        return dateFormatter(template: "MMMd").string(from: date)
    }

    static func longDate(_ date: Date) -> String {
        dateFormatter(template: "yMMMdHHmm").string(from: date)
    }

    static func weekday(_ date: Date) -> String {
        dateFormatter(template: "EEE").string(from: date)
    }

    static func axisLabel(for date: Date, range: TrendRange) -> String {
        switch range {
        case .sevenDays: weekday(date)
        case .thirtyDays, .month: dateFormatter(template: "Md").string(from: date)
        }
    }

    static func dayTitle(_ date: Date) -> String {
        dateFormatter(template: "MMMdEEE").string(from: date)
    }

    static func greeting(for date: Date = .now, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 0..<5: L10n.string("夜深了")
        case 5..<12: L10n.string("早上好")
        case 12..<18: L10n.string("下午好")
        default: L10n.string("晚上好")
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
