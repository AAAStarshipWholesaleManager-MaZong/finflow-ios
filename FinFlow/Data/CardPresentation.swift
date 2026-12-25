import Foundation
import SwiftUI

// MARK: - Card theme

enum CardThemeID: String, CaseIterable, Identifiable {
    case obsidianPremium = "obsidian-premium"
    case deepOcean = "deep-ocean-geometric"
    case cobaltOrbit = "cobalt-orbit"
    case titanium = "titanium-platinum"
    case emerald = "emerald-architecture"
    case pearl = "pearl-linework"
    case polyhedral = "polyhedral-signature"
    case graphite = "graphite-facets"
    case heritageRed = "heritage-red"
    case custom = "custom"

    var id: String { rawValue }

    static let backgroundThemes: [CardThemeID] = [
        .obsidianPremium, .deepOcean, .cobaltOrbit, .titanium,
        .emerald, .pearl, .polyhedral, .graphite, .heritageRed
    ]

    static let selectable: [CardThemeID] = backgroundThemes + [.custom]

    var title: String {
        switch self {
        case .obsidianPremium: "黑曜石"
        case .deepOcean: "深海几何"
        case .cobaltOrbit: "钴蓝轨道"
        case .titanium: "钛金"
        case .emerald: "极光建筑"
        case .pearl: "珍珠线稿"
        case .polyhedral: "多面体"
        case .graphite: "石墨"
        case .heritageRed: "朱砂金"
        case .custom: "自定义图片"
        }
    }

    var assetName: String? {
        switch self {
        case .obsidianPremium: "CardThemeObsidian"
        case .deepOcean: "CardThemeDeepOcean"
        case .cobaltOrbit: "CardThemeCobalt"
        case .titanium: "CardThemeTitanium"
        case .emerald: "CardThemeEmerald"
        case .pearl: "CardThemePearl"
        case .polyhedral: "CardThemePolyhedral"
        case .graphite: "CardThemeGraphite"
        case .heritageRed: "CardThemeHeritage"
        case .custom: nil
        }
    }

    /// Light metallic art (titanium, pearl) needs dark ink; the rest use ivory.
    var isLightArt: Bool {
        self == .titanium || self == .pearl
    }

    var primaryText: Color {
        isLightArt ? Color(hex: 0x172027) : Color(hex: 0xF4F7FA)
    }

    var secondaryText: Color {
        isLightArt ? Color(hex: 0x45525B) : Color(hex: 0xF4F7FA).opacity(0.72)
    }

    var overlayFill: Color {
        isLightArt ? Color.black.opacity(0.07) : Color.white.opacity(0.13)
    }

    var overlayStroke: Color {
        isLightArt ? Color.black.opacity(0.12) : Color.white.opacity(0.20)
    }

    static func defaultTheme(for type: AccountType, issuer: CardIssuer?) -> CardThemeID {
        if let issuer, let preferred = CardThemeID(rawValue: issuer.defaultThemeID) {
            return preferred
        }
        switch type {
        case .creditCard: return .obsidianPremium
        case .alipay: return .cobaltOrbit
        case .wechat: return .emerald
        case .paypal: return .deepOcean
        case .cash: return .titanium
        case .investment: return .graphite
        case .debitCard, .bankCard, .custom: return .cobaltOrbit
        }
    }
}

// MARK: - Card network

enum CardNetwork: String, CaseIterable, Identifiable {
    case unknown
    case visa
    case mastercard
    case unionpay
    case amex
    case jcb
    case discover

    var id: String { rawValue }

    static let selectable: [CardNetwork] = [.visa, .mastercard, .unionpay, .amex, .jcb, .discover]

    var title: String {
        switch self {
        case .unknown: "未设置"
        case .visa: "Visa"
        case .mastercard: "Mastercard"
        case .unionpay: "银联"
        case .amex: "American Express"
        case .jcb: "JCB"
        case .discover: "Discover"
        }
    }

    /// Neutral text used when a network mark cannot be shown. The bundled
    /// network assets are the real Visa / Mastercard / UnionPay / Amex / JCB /
    /// Discover marks, sourced from public vector libraries rather than drawn
    /// by this project.
    var badgeText: String {
        switch self {
        case .unknown: ""
        case .visa: "VISA"
        case .mastercard: "Mastercard"
        case .unionpay: "UnionPay"
        case .amex: "AMEX"
        case .jcb: "JCB"
        case .discover: "Discover"
        }
    }

    var accessibilityLabel: String {
        self == .unknown ? "卡组织未设置" : title
    }

    var logoAssetName: String? {
        switch self {
        case .unknown: return nil
        case .visa: return "NetworkVisa"
        case .mastercard: return "NetworkMastercard"
        case .unionpay: return "NetworkUnionPay"
        case .amex: return "NetworkAmex"
        case .jcb: return "NetworkJCB"
        case .discover: return "NetworkDiscover"
        }
    }

    /// Visa and Discover assets are single-colour wordmarks rendered as templates
    /// so they adapt to dark/light card art; Mastercard/UnionPay/Amex/JCB keep
    /// their full-colour network marks.
    var logoUsesTemplate: Bool {
        self == .visa || self == .discover
    }
}

// MARK: - Presentation

/// Display-only card projection. Deliberately contains no full PAN, CVV, PIN,
/// expiry or magnetic-stripe fields. Only the manually recorded last four
/// digits are ever shown.
struct BankCardPresentation {
    let accountID: UUID
    let issuerId: String?
    let issuerDisplayName: String
    let issuerEnglishName: String
    let issuerSubtitle: String?
    let issuerLogoAssetName: String?
    let cardTypeTitle: String
    let cardTypeEnglishTitle: String
    let network: CardNetwork
    let theme: CardThemeID
    let displayLast4: String?
    let accountName: String
    let accountNote: String
    let currencyCode: String
    let balance: Decimal
    let connectionStatus: FinancialConnectionStatus
    let lastSyncedAt: Date?
    let providerName: String
    let customArtworkData: Data?
    let isDefault: Bool

    init(account: Account, balance: Decimal, isDefault: Bool? = nil) {
        let issuer = CardIssuerRegistry.issuer(id: account.cardIssuerID)
            ?? CardIssuerRegistry.match(name: account.name)
        let customIssuer = (account.customIssuerName ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedIssuerName: String
        if let issuer {
            resolvedIssuerName = issuer.localizedName
        } else if !customIssuer.isEmpty {
            resolvedIssuerName = customIssuer
        } else if account.type.isBankCardStyle {
            resolvedIssuerName = account.name
        } else {
            resolvedIssuerName = account.type.title
        }

        var subtitle: String?
        if let issuer {
            let local = issuer.nameLocal.trimmingCharacters(in: .whitespacesAndNewlines)
            if !local.isEmpty && local.caseInsensitiveCompare(issuer.localizedName) != .orderedSame {
                subtitle = local
            }
        }

        let digits = (account.lastFourDigits ?? "").filter { $0.isNumber }
        let last4 = digits.isEmpty ? nil : String(digits.suffix(4))

        self.accountID = account.id
        self.issuerId = issuer?.id ?? (account.cardIssuerID?.isEmpty == false ? account.cardIssuerID : nil)
        self.issuerDisplayName = resolvedIssuerName
        self.issuerEnglishName = issuer?.englishDisplayName ?? Self.providerEnglishName(for: account.type)
        self.issuerSubtitle = subtitle
        self.issuerLogoAssetName = issuer?.logoAssetName ?? Self.providerLogoAssetName(for: account.type)
        self.cardTypeTitle = account.type.cardFaceTitle
        self.cardTypeEnglishTitle = account.type.cardTypeEnglishTitle
        self.network = CardNetwork(rawValue: account.cardNetworkRaw ?? "") ?? .unknown
        self.theme = Self.resolveTheme(for: account, issuer: issuer)
        self.displayLast4 = last4
        self.accountName = account.name
        self.accountNote = account.note.trimmingCharacters(in: .whitespacesAndNewlines)
        self.currencyCode = account.displayCurrencyCode
        self.balance = balance
        self.connectionStatus = account.connectionStatus
        self.lastSyncedAt = account.lastSyncedAt
        self.providerName = account.providerDisplayName
        self.customArtworkData = account.cardArtworkData
        self.isDefault = isDefault ?? (account.isDefaultAccount == true)
    }

    private static func resolveTheme(for account: Account, issuer: CardIssuer?) -> CardThemeID {
        if let raw = account.cardThemeID, let stored = CardThemeID(rawValue: raw) {
            return stored
        }
        return CardThemeID.defaultTheme(for: account.type, issuer: issuer)
    }

    private static func providerEnglishName(for type: AccountType) -> String {
        switch type {
        case .alipay, .wechat, .paypal: return "MOBILE WALLET"
        case .cash: return "CASH RESERVE"
        case .investment: return "INVESTMENT PORTFOLIO"
        case .custom: return "PERSONAL ACCOUNT"
        case .debitCard, .creditCard, .bankCard: return type.cardTypeEnglishTitle
        }
    }

    private static func providerLogoAssetName(for type: AccountType) -> String? {
        switch type {
        case .alipay: return "BrandLogoAlipay"
        case .wechat: return "BrandLogoWeChat"
        case .paypal: return "BrandLogoPayPal"
        case .cash: return "BrandLogoCash"
        case .investment: return "BrandLogoInvestment"
        case .debitCard, .creditCard, .bankCard, .custom: return nil
        }
    }

    var maskedTail: String? {
        guard let displayLast4 else { return nil }
        return "•••• \(displayLast4)"
    }

    var statusTitle: String {
        connectionStatus == .manual ? "手动维护" : connectionStatus.title
    }

    /// Short status line that fits inside the card's balance chip.
    var cardStatusLine: String {
        switch connectionStatus {
        case .manual: return "手动维护"
        case .connected: return "已连接"
        case .syncing: return "同步中"
        case .reauthorizationRequired: return "需重新授权"
        case .failed: return "连接失败"
        case .unavailable: return "不可用"
        }
    }

    var accessibilitySummary: String {
        var parts = [issuerDisplayName, cardTypeTitle, currencyCode]
        if network != .unknown { parts.append(network.title) }
        if let maskedTail { parts.append("卡号 \(maskedTail)") }
        parts.append(connectionStatus.title)
        return parts.joined(separator: "，")
    }

    var backgroundAssetName: String {
        if theme == .custom {
            if customArtworkData != nil { return CardThemeID.graphite.assetName ?? "CardThemeGraphite" }
            return CardThemeID.graphite.assetName ?? "CardThemeGraphite"
        }
        return theme.assetName ?? "CardThemeGraphite"
    }
}

extension AccountType {
    var isBankCardStyle: Bool {
        switch self {
        case .debitCard, .creditCard, .bankCard: return true
        default: return false
        }
    }

    var cardFaceTitle: String {
        switch self {
        case .debitCard: "借记卡"
        case .creditCard: "信用卡"
        case .bankCard: "银行卡"
        case .cash: "现金"
        case .wechat: "微信支付"
        case .alipay: "支付宝"
        case .paypal: "PayPal"
        case .investment: "投资账户"
        case .custom: "自定义账户"
        }
    }

    var cardTypeEnglishTitle: String {
        switch self {
        case .debitCard: "DEBIT"
        case .creditCard: "CREDIT"
        case .bankCard: "BANK CARD"
        case .cash: "CASH"
        case .wechat: "WECHAT PAY"
        case .alipay: "ALIPAY"
        case .paypal: "PAYPAL"
        case .investment: "INVESTMENT"
        case .custom: "CUSTOM"
        }
    }
}

extension CardIssuer {
    var englishDisplayName: String {
        if let name = CardIssuerRegistry.englishNames[id] {
            return name
        }
        let local = nameLocal.trimmingCharacters(in: .whitespacesAndNewlines)
        if !local.isEmpty,
           local.range(of: "[A-Za-z]", options: .regularExpression) != nil {
            return local.uppercased()
        }
        return displayCode.uppercased()
    }
}

extension CardIssuerRegistry {
    static let englishNames: [String: String] = [
        "cmb": "CHINA MERCHANTS BANK",
        "icbc": "INDUSTRIAL AND COMMERCIAL BANK OF CHINA",
        "ccb": "CHINA CONSTRUCTION BANK",
        "abc": "AGRICULTURAL BANK OF CHINA",
        "boc": "BANK OF CHINA",
        "bocom": "BANK OF COMMUNICATIONS",
        "psbc": "POSTAL SAVINGS BANK OF CHINA",
        "cmbc": "CHINA MINSHENG BANK",
        "citic": "CHINA CITIC BANK",
        "spdb": "SHANGHAI PUDONG DEVELOPMENT BANK",
        "cib": "INDUSTRIAL BANK",
        "pingan": "PING AN BANK",
        "ceb": "CHINA EVERBRIGHT BANK",
        "cgb": "CHINA GUANGFA BANK",
        "hxb": "HUAXIA BANK",
        "bob": "BANK OF BEIJING",
        "bos": "BANK OF SHANGHAI",
        "nbcb": "BANK OF NINGBO",
        "bankofjiangsu": "BANK OF JIANGSU",
        "hsbc": "HSBC",
        "hangseng": "HANG SENG BANK",
        "bochk": "BANK OF CHINA (HONG KONG)",
        "scb-hk": "STANDARD CHARTERED",
        "bea": "BANK OF EAST ASIA",
        "za": "ZA BANK",
        "dbs-hk": "DBS BANK",
        "chase": "JPMORGAN CHASE",
        "bofa": "BANK OF AMERICA",
        "wellsfargo": "WELLS FARGO",
        "citi": "CITIBANK",
        "capitalone": "CAPITAL ONE",
        "discover": "DISCOVER",
        "pnc": "PNC BANK",
        "schwab": "CHARLES SCHWAB",
        "usbank": "U.S. BANK",
        "td-canada": "TD CANADA TRUST",
        "td-us": "TD BANK",
        "rbc": "ROYAL BANK OF CANADA",
        "scotiabank": "SCOTIABANK",
        "bmo": "BANK OF MONTREAL",
        "cibc": "CIBC",
        "barclays": "BARCLAYS",
        "lloyds": "LLOYDS BANK",
        "natwest": "NATWEST",
        "monzo": "MONZO",
        "revolut": "REVOLUT",
        "n26": "N26",
        "bnp": "BNP PARIBAS",
        "db": "DEUTSCHE BANK",
        "santander": "SANTANDER",
        "ing": "ING",
        "mufg": "MUFG BANK",
        "smbc": "SMBC",
        "mizuho": "MIZUHO BANK",
        "rakuten": "RAKUTEN BANK",
        "dbs": "DBS BANK",
        "ocbc": "OCBC BANK",
        "uob": "UOB",
        "kb": "KB KOOKMIN BANK",
        "shinhan": "SHINHAN BANK",
        "hana": "HANA BANK",
        "woori": "WOORI BANK",
        "comm-bank": "COMMONWEALTH BANK",
        "anz": "ANZ",
        "westpac": "WESTPAC",
        "nab": "NAB",
        "fubon": "TAIPEI FUBON BANK"
    ]
}
