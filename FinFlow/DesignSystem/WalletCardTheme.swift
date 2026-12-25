import SwiftUI

struct WalletCardTheme: Equatable {
    let id: String
    let top: Color
    let bottom: Color
    let primaryText: Color
    let secondaryText: Color
    let accent: Color

    var background: LinearGradient {
        LinearGradient(
            colors: [top, bottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Card materials are intentionally opaque, not glass. Each institution keeps a
/// vivid, brand-tinted gradient so cards feel recognisable and lively while the
/// Wallet still reads as one family instead of a rainbow.
enum WalletCardThemePalette {
    private static let ivory = Color(hex: 0xF4EFE5)
    private static let warmSecondary = Color(hex: 0xF4EFE5).opacity(0.68)

    static func theme(for account: Account) -> WalletCardTheme {
        switch account.type {
        case .alipay:
            return WalletCardTheme(
                id: "alipay",
                top: Color(hex: 0x2F5FE0),
                bottom: Color(hex: 0x172F8F),
                primaryText: ivory,
                secondaryText: warmSecondary,
                accent: Color(hex: 0xC6D8FF)
            )
        case .wechat:
            return WalletCardTheme(
                id: "wechat",
                top: Color(hex: 0x1E9A58),
                bottom: Color(hex: 0x0D5630),
                primaryText: ivory,
                secondaryText: warmSecondary,
                accent: Color(hex: 0xC5F5D8)
            )
        case .paypal:
            return WalletCardTheme(
                id: "paypal",
                top: Color(hex: 0x2D55C8),
                bottom: Color(hex: 0x101F60),
                primaryText: ivory,
                secondaryText: warmSecondary,
                accent: Color(hex: 0xC0D1FF)
            )
        case .cash:
            return WalletCardTheme(
                id: "cash",
                top: Color(hex: 0xF4EFE4),
                bottom: Color(hex: 0xD9D0BF),
                primaryText: Color(hex: 0x23211E),
                secondaryText: Color(hex: 0x5C554B),
                accent: Color(hex: 0x0A8A6B)
            )
        case .investment:
            return WalletCardTheme(
                id: "investment",
                top: Color(hex: 0x1E5A45),
                bottom: Color(hex: 0x0B261D),
                primaryText: ivory,
                secondaryText: warmSecondary,
                accent: Color(hex: 0xA9E2CB)
            )
        case .debitCard, .bankCard, .creditCard, .custom:
            // Real bank names win over arbitrary stored colours. This keeps
            // 招行 red, 建行 blue, 工行 crimson, 农行 green, etc. recognisable.
            if let named = bankTheme(forName: account.name) {
                return named
            }
            return fallbackTheme(for: account)
        }
    }

    /// Returns a theme when the account name identifies a known bank. The
    /// editor also uses this to hide the free colour picker for real banks.
    static func bankTheme(forName name: String) -> WalletCardTheme? {
        let normalized = name
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "　", with: "")
        guard !normalized.isEmpty else { return nil }

        // Longer brand names first to avoid CMB matching CMBC, etc.
        let institutions: [(keys: [String], theme: WalletCardTheme)] = [
            (["民生", "cmbc"], bank("cmbc", 0x1E4D4A, 0x0A1F1E, 0xA9DAD3)),
            (["招商", "招行", "cmb"], bank("cmb", 0x8C1C2D, 0x3E0A13, 0xF0B3B3)),
            (["工商", "工行", "icbc"], bank("icbc", 0x961B1E, 0x43090B, 0xEEADA8)),
            (["建设", "建行", "ccb"], bank("ccb", 0x1A548F, 0x0A2547, 0xB5D2F4)),
            (["农业", "农行", "abc"], bank("abc", 0x167A44, 0x08391F, 0xB4E0C0)),
            // "bocom" contains "boc", so 交通银行 must be tested before 中国银行.
            (["交通银行", "交行", "bocom"], bank("bocom", 0x1A5A8C, 0x0A2A43, 0xADC8E4)),
            (["中国银行", "中行", "boc"], bank("boc", 0x861C28, 0x3B0A10, 0xEDB6B8)),
            (["邮储", "邮政", "psbc"], bank("psbc", 0x1A7A3E, 0x083A1D, 0xB6E0BC)),
            (["中信", "citic"], bank("citic", 0x8A1C29, 0x3D0A10, 0xEDB5B7)),
            (["浦发", "spdb"], bank("spdb", 0x18578F, 0x08294A, 0xAFCDF0)),
            (["兴业", "cib"], bank("cib", 0x1A5682, 0x09293F, 0xAECBE4)),
            (["平安银行", "平安", "pab"], bank("pab", 0x8A3F18, 0x3C1908, 0xF0C19D)),
            (["光大", "ceb"], bank("ceb", 0x4A3680, 0x1E123D, 0xD9C3F0)),
            (["华夏", "hxb"], bank("hxb", 0x881B1B, 0x3B0808, 0xEDB3B0)),
            (["广发", "cgb"], bank("cgb", 0x8A1B32, 0x3B0A15, 0xEFB0C0)),
            (["北京银行", "bob"], bank("bob", 0x18567E, 0x08283E, 0xAFCDE8)),
            (["上海银行", "bos"], bank("bos", 0x195C7A, 0x082B3A, 0xACCEE0)),
            (["宁波", "ncb"], bank("ncb", 0x8B5018, 0x3E2008, 0xF0C29B)),
            (["汇丰", "hsbc"], bank("hsbc", 0x8A1B21, 0x3C080B, 0xECB2B4)),
            (["渣打", "scb"], bank("scb", 0x14645C, 0x082D2A, 0xB0DBD4)),
            (["花旗", "citi"], bank("citi", 0x1A5898, 0x082C54, 0xB3D0F4)),
            (["摩根大通", "chase", "jpmorgan"], bank("chase", 0x1D4475, 0x0B1D34, 0xB4C8E0)),
            (["美国银行", "bankofamerica", "bofa"], bank("bofa", 0x8A1B20, 0x3C080C, 0xEDB4B7)),
            (["星展", "dbs"], bank("dbs", 0x8C1B2C, 0x3C0914, 0xEEB2BE))
        ]

        for institution in institutions
        where institution.keys.contains(where: { normalized.contains($0) }) {
            return institution.theme
        }
        return nil
    }

    private static func bank(
        _ id: String,
        _ top: UInt32,
        _ bottom: UInt32,
        _ accent: UInt32
    ) -> WalletCardTheme {
        WalletCardTheme(
            id: "bank.\(id)",
            top: Color(hex: top),
            bottom: Color(hex: bottom),
            primaryText: ivory,
            secondaryText: warmSecondary,
            accent: Color(hex: accent)
        )
    }

    private static func fallbackTheme(for account: Account) -> WalletCardTheme {
        let color = account.colorHex.uppercased()
        if ["#172554", "#1D3A75", "#2563EB", "#3B82F6"].contains(color) {
            return bank("deep-sea", 0x1A4E8E, 0x0A2448, 0xAFCCF0)
        }
        if ["#10B981", "#1F6F60", "#2C755B", "#14B8A6"].contains(color) {
            return bank("emerald", 0x1A6B4E, 0x0A2C1F, 0xADDDC3)
        }
        if ["#94A3B8", "#64748B", "#6F7680", "#9CA3AF"].contains(color) {
            return WalletCardTheme(
                id: "silver",
                top: Color(hex: 0xE4DED3),
                bottom: Color(hex: 0xA9A298),
                primaryText: Color(hex: 0x22211F),
                secondaryText: Color(hex: 0x4F4941),
                accent: Color(hex: 0x0A8A6B)
            )
        }
        return bank("graphite", 0x34313A, 0x141318, 0x8BE0C4)
    }
}
