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

enum WalletCardThemePalette {
    static func theme(for account: Account) -> WalletCardTheme {
        switch account.type {
        case .alipay:
            return WalletCardTheme(
                id: "alipay",
                top: Color(hex: 0x2488FF),
                bottom: Color(hex: 0x0B4DBA),
                primaryText: .white,
                secondaryText: Color.white.opacity(0.72),
                accent: Color(hex: 0x8FD3FF)
            )
        case .wechat:
            return WalletCardTheme(
                id: "wechat",
                top: Color(hex: 0x2EB56C),
                bottom: Color(hex: 0x0E7543),
                primaryText: .white,
                secondaryText: Color.white.opacity(0.72),
                accent: Color(hex: 0xA6F0C5)
            )
        case .paypal:
            return WalletCardTheme(
                id: "paypal",
                top: Color(hex: 0x1E4FA8),
                bottom: Color(hex: 0x071E55),
                primaryText: .white,
                secondaryText: Color.white.opacity(0.72),
                accent: Color(hex: 0x8CB8FF)
            )
        case .cash:
            return WalletCardTheme(
                id: "cash",
                top: Color(hex: 0xF6F4ED),
                bottom: Color(hex: 0xDAD7CF),
                primaryText: Color(hex: 0x191B1D),
                secondaryText: Color(hex: 0x5E6265),
                accent: Color(hex: 0x2F7A66)
            )
        case .investment:
            return WalletCardTheme(
                id: "investment",
                top: Color(hex: 0x2E3336),
                bottom: Color(hex: 0x0F1113),
                primaryText: .white,
                secondaryText: Color.white.opacity(0.66),
                accent: Color(hex: 0x8ACAB8)
            )
        case .creditCard:
            return WalletCardTheme(
                id: "credit",
                top: Color(hex: 0x2E3134),
                bottom: Color(hex: 0x0D0E10),
                primaryText: .white,
                secondaryText: Color.white.opacity(0.66),
                accent: Color(hex: 0xC8A56A)
            )
        case .bankCard, .debitCard, .custom:
            return bankTheme(for: account)
        }
    }

    private static func bankTheme(for account: Account) -> WalletCardTheme {
        let color = account.colorHex.uppercased()
        if ["#172554", "#1D3A75", "#2563EB", "#3B82F6"].contains(color) {
            return WalletCardTheme(
                id: "deep-sea",
                top: Color(hex: 0x1B365D),
                bottom: Color(hex: 0x091627),
                primaryText: .white,
                secondaryText: Color.white.opacity(0.68),
                accent: Color(hex: 0x8DB7E8)
            )
        }
        if ["#10B981", "#1F6F60", "#2C755B", "#14B8A6"].contains(color) {
            return WalletCardTheme(
                id: "emerald",
                top: Color(hex: 0x1D5D4D),
                bottom: Color(hex: 0x0A201B),
                primaryText: .white,
                secondaryText: Color.white.opacity(0.68),
                accent: Color(hex: 0x9FE0CB)
            )
        }
        if ["#94A3B8", "#64748B", "#6F7680", "#9CA3AF"].contains(color) {
            return WalletCardTheme(
                id: "silver",
                top: Color(hex: 0xD8D9D5),
                bottom: Color(hex: 0xA6A9A7),
                primaryText: Color(hex: 0x17191B),
                secondaryText: Color(hex: 0x4F5355),
                accent: Color(hex: 0x2F7A66)
            )
        }
        // Graphite is the default brand card. Custom accounts can still pick a
        // preset colour in the editor to switch between the four named themes.
        return WalletCardTheme(
            id: "graphite",
            top: Color(hex: 0x36393C),
            bottom: Color(hex: 0x0F1012),
            primaryText: .white,
            secondaryText: Color.white.opacity(0.68),
            accent: Color(hex: 0x8ACAB8)
        )
    }
}
