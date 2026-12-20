import SwiftUI
import UIKit

// MARK: - Colour

enum FinFlowColor {
    static let background = Color.dynamic(light: 0xF7F8FA, dark: 0x070B14)
    static let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x101827)
    static let surfaceElevated = Color.dynamic(light: 0xFFFFFF, dark: 0x162033)
    static let surfaceMuted = Color.dynamic(light: 0xF1F4F8, dark: 0x1B2537)

    static let ink = Color.dynamic(light: 0x111827, dark: 0xF8FAFC)
    static let textSecondary = Color.dynamic(light: 0x6B7280, dark: 0x94A3B8)
    static let textTertiary = Color.dynamic(light: 0x9CA3AF, dark: 0x64748B)
    static let hairline = Color.dynamic(light: 0xE8ECF2, dark: 0x223047)

    static let brand = Color(hex: 0x10B981)
    static let brandSecondary = Color(hex: 0x34D399)
    static let brandInk = Color.dynamic(light: 0x047857, dark: 0x34D399)
    static let navy = Color(hex: 0x172554)
    static let neutralAccent = Color.dynamic(light: 0x172554, dark: 0x93C5FD)

    static let income = Color.dynamic(light: 0x16A34A, dark: 0x4ADE80)
    static let expense = Color.dynamic(light: 0xEF4444, dark: 0xF87171)
    static let transfer = Color.dynamic(light: 0x6366F1, dark: 0x818CF8)
    static let warning = Color.dynamic(light: 0xF59E0B, dark: 0xFBBF24)

    static let segmentedTrack = Color.dynamic(light: 0xF1F4F8, dark: 0x1B2537)
    static let segmentedThumb = Color.dynamic(light: 0xFFFFFF, dark: 0x273244)
    static let tabSelection = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.13)
            : UIColor.white.withAlphaComponent(0.58)
    })
    static let tabSelectionEdge = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.10)
            : UIColor.white.withAlphaComponent(0.85)
    })
    static let glassTintFallback = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(hex: 0x111A2C).withAlphaComponent(0.56)
            : UIColor.white.withAlphaComponent(0.24)
    })
    static let cardShadow = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.28)
            : UIColor(hex: 0x0F172A).withAlphaComponent(0.06)
    })
    static let glassEdge = LinearGradient(
        colors: [
            Color.white.opacity(0.86),
            Color.white.opacity(0.16),
            Color.white.opacity(0.44)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }

    /// Accepts `#RRGGBB` or `RRGGBB`; falls back to a neutral category colour.
    init(hexString: String, fallback: UInt32 = 0x94A3B8) {
        let cleaned = hexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        let value = UInt32(cleaned, radix: 16) ?? fallback
        self.init(hex: cleaned.count == 6 ? value : fallback)
    }

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255
        let green = CGFloat((hex >> 8) & 0xFF) / 255
        let blue = CGFloat(hex & 0xFF) / 255
        self.init(red: red, green: green, blue: blue, alpha: 1)
    }
}

// MARK: - Metrics

enum FinFlowSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

enum FinFlowRadius {
    static let largeCard: CGFloat = 28
    static let card: CGFloat = 24
    static let compactCard: CGFloat = 20
    static let input: CGFloat = 18
    static let tile: CGFloat = 16
    static let control: CGFloat = 14
    static let chip: CGFloat = 12
}

enum FinFlowFont {
    static let pageTitle = Font.system(size: 24, weight: .bold)
    static let sectionTitle = Font.system(size: 17, weight: .semibold)
    static let cardTitle = Font.system(size: 15, weight: .semibold)
    static let body = Font.system(size: 15, weight: .regular)
    static let caption = Font.system(size: 11.5, weight: .medium)
    static let eyebrow = Font.system(size: 11, weight: .semibold)
}

enum FinFlowMotion {
    static let quick = Animation.spring(response: 0.26, dampingFraction: 0.84)
    static let selection = Animation.spring(response: 0.36, dampingFraction: 0.82)
    static let value = Animation.snappy(duration: 0.28)
}

// MARK: - Semantic tints

extension TransactionKind {
    var tint: Color {
        switch self {
        case .expense: FinFlowColor.expense
        case .income: FinFlowColor.income
        case .transfer: FinFlowColor.transfer
        }
    }

    var symbolName: String {
        switch self {
        case .expense: "arrow.up.right"
        case .income: "arrow.down.left"
        case .transfer: "arrow.left.arrow.right"
        }
    }
}
