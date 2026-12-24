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

/// Card materials are intentionally opaque, not glass. Each institution gets
/// a deep, warm-charcoal interpretation of its brand colour so the Wallet still
/// feels like one family instead of a rainbow.
enum WalletCardThemePalette {
    private static let ivory = Color(hex: 0xF4EFE5)
    private static let warmSecondary = Color(hex: 0xF4EFE5).opacity(0.68)

    static func theme(for account: Account) -> WalletCardTheme {
        switch account.type {
        case .alipay:
            return WalletCardTheme(
                id: "alipay",
                top: Color(hex: 0x1D6CD8),
                bottom: Color(hex: 0x0A3A85),
                primaryText: .white,
                secondaryText: Color.white.opacity(0.72),
                accent: Color(hex: 0x9ED2FF)
            )
        case .wechat:
            return WalletCardTheme(
                id: "wechat",
                top: Color(hex: 0x2B9860),
                bottom: Color(hex: 0x0C5A34),
                primaryText: .white,
                secondaryText: Color.white.opacity(0.72),
                accent: Color(hex: 0xAAEAC4)
            )
        case .paypal:
            return WalletCardTheme(
                id: "paypal",
                top: Color(hex: 0x1D4C98),
                bottom: Color(hex: 0x071B47),
                primaryText: .white,
                secondaryText: Color.white.opacity(0.72),
                accent: Color(hex: 0x9DC2FF)
            )
        case .cash:
            return WalletCardTheme(
                id: "cash",
                top: Color(hex: 0xF2EEE4),
                bottom: Color(hex: 0xD6CFC1),
                primaryText: Color(hex: 0x23211E),
                secondaryText: Color(hex: 0x625C53),
                accent: Color(hex: 0x3A7767)
            )
        case .investment:
            return WalletCardTheme(
                id: "investment",
                top: Color(hex: 0x203B35),
                bottom: Color(hex: 0x0C1814),
                primaryText: ivory,
                secondaryText: warmSecondary,
                accent: Color(hex: 0x9BC9B9)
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
            (["民生", "cmbc"], bank("cmbc", 0x1E3D3C, 0x0A1B1A, 0x9DC8C2)),
            (["招商", "招行", "cmb"], bank("cmb", 0x4A1D22, 0x1A0B0E, 0xD7A7A5)),
            (["工商", "工行", "icbc"], bank("icbc", 0x4A181A, 0x1B090A, 0xD8A29E)),
            (["建设", "建行", "ccb"], bank("ccb", 0x17385F, 0x081A2E, 0x9DBDE0)),
            (["农业", "农行", "abc"], bank("abc", 0x18402B, 0x08190F, 0xA0C8AD)),
            // "bocom" contains "boc", so 交通银行 must be tested before 中国银行.
            (["交通银行", "交行", "bocom"], bank("bocom", 0x1B3C58, 0x0A1B27, 0x9AB8D0)),
            (["中国银行", "中行", "boc"], bank("boc", 0x451B22, 0x190A0D, 0xD6A6A8)),
            (["邮储", "邮政", "psbc"], bank("psbc", 0x1D4127, 0x0A1B0F, 0xA5C7A9)),
            (["中信", "citic"], bank("citic", 0x471D23, 0x1A0B0E, 0xD5A6A8)),
            (["浦发", "spdb"], bank("spdb", 0x1A3C5C, 0x091A2A, 0x9EBDE0)),
            (["兴业", "cib"], bank("cib", 0x1F3C56, 0x0B1B28, 0x9CB9D2)),
            (["平安银行", "平安", "pab"], bank("pab", 0x4A2A1C, 0x1A0F09, 0xD8B295)),
            (["光大", "ceb"], bank("ceb", 0x332A3F, 0x130F18, 0xC2B1CD)),
            (["华夏", "hxb"], bank("hxb", 0x471A1A, 0x1A0909, 0xD4A3A2)),
            (["广发", "cgb"], bank("cgb", 0x481C26, 0x1A0B0F, 0xD5A5AA)),
            (["北京银行", "bob"], bank("bob", 0x1B3B52, 0x0A1925, 0x9FBAD0)),
            (["上海银行", "bos"], bank("bos", 0x1E3E4D, 0x0A1B21, 0x9DBFCC)),
            (["宁波", "ncb"], bank("ncb", 0x4A301A, 0x1C1008, 0xD6B08C)),
            (["汇丰", "hsbc"], bank("hsbc", 0x481B1C, 0x1A0A0B, 0xD3A2A2)),
            (["渣打", "scb"], bank("scb", 0x183E3B, 0x091B1A, 0x9CC5BF)),
            (["花旗", "citi"], bank("citi", 0x1A3D64, 0x081A2C, 0x9CBBDF)),
            (["摩根大通", "chase", "jpmorgan"], bank("chase", 0x1C3048, 0x0A121C, 0x9FB2C8)),
            (["美国银行", "bankofamerica", "bofa"], bank("bofa", 0x4A1D21, 0x1A0B0E, 0xD4A3A5)),
            (["星展", "dbs"], bank("dbs", 0x4A2027, 0x1A0B0F, 0xD6A8AC))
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
            return bank("deep-sea", 0x17385F, 0x081A2E, 0x9DBDE0)
        }
        if ["#10B981", "#1F6F60", "#2C755B", "#14B8A6"].contains(color) {
            return bank("emerald", 0x1B4031, 0x09160F, 0x9BC9B6)
        }
        if ["#94A3B8", "#64748B", "#6F7680", "#9CA3AF"].contains(color) {
            return WalletCardTheme(
                id: "silver",
                top: Color(hex: 0xDDD8CE),
                bottom: Color(hex: 0xA9A49B),
                primaryText: Color(hex: 0x22211F),
                secondaryText: Color(hex: 0x56514A),
                accent: Color(hex: 0x3A7767)
            )
        }
        return bank("graphite", 0x2F2C28, 0x131210, 0x8BC5B3)
    }
}
