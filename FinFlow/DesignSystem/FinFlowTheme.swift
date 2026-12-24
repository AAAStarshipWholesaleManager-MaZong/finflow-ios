import SwiftUI
import UIKit

// MARK: - Colour

/// One neutral ramp, three text roles and a single low-saturation emerald accent.
/// Surfaces defer to the system semantic colours so light and dark mode are each
/// designed by iOS rather than being inverted copies.
enum FinFlowColor {
    // FinFlow Black Edition: warm paper in light mode, true black in dark mode.
    // Black + neutral grey carry the brand; emerald is reserved for meaning.
    static let background = Color.dynamic(light: 0xF5F5F2, dark: 0x101112)
    static let groupedBackground = Color.dynamic(light: 0xF5F5F2, dark: 0x101112)
    static let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x1A1C1E)
    static let groupedSurface = Color.dynamic(light: 0xFFFFFF, dark: 0x1A1C1E)
    static let surfaceElevated = Color.dynamic(light: 0xFFFFFF, dark: 0x24272A)
    static let surfaceMuted = Color.dynamic(light: 0xEBEBE7, dark: 0x272A2C)

    static let ink = Color.dynamic(light: 0x17191B, dark: 0xF4F4F1)
    static let textSecondary = Color.dynamic(light: 0x85888B, dark: 0xA4A7A9)
    static let textTertiary = Color.dynamic(light: 0xAAACAD, dark: 0x707376)
    static let hairline = Color.dynamic(light: 0xE5E5E2, dark: 0x2C2F31)

    /// Primary control fill. In dark mode the primary action flips to warm white,
    /// keeping the black/white brand contrast without losing contrast on black.
    static let brand = Color.dynamic(light: 0x101112, dark: 0xF3F3F0)
    static let onBrand = Color.dynamic(light: 0xFFFFFF, dark: 0x101112)
    static let brandSecondary = Color.dynamic(light: 0x7E9F98, dark: 0x5B7F78)
    /// Low-saturation emerald used for links, positive accents and selection.
    static let brandInk = Color.dynamic(light: 0x2F7A66, dark: 0x8ACAB8)
    static let navy = brand
    static let neutralAccent = Color.dynamic(light: 0x4E5B57, dark: 0xA5B4B0)

    // Semantic tints stay desaturated so they read as data, not alerts.
    static let income = Color.dynamic(light: 0x2C755B, dark: 0x83C4A5)
    static let expense = Color.dynamic(light: 0xA65555, dark: 0xDAA0A0)
    static let transfer = Color.dynamic(light: 0x586A86, dark: 0x97A8C2)
    static let warning = Color.dynamic(light: 0x9A6B29, dark: 0xD3AB69)

    static let segmentedTrack = Color.dynamic(light: 0xEBEBE7, dark: 0x272A2C)
    static let segmentedThumb = Color.dynamic(light: 0xFFFFFF, dark: 0x3A3D40)

    // Content placed on the old navy hero: kept for source compatibility, now
    // mapped to the neutral text roles so no screen depends on the gradient.
    static let heroPill = Color(uiColor: .tertiarySystemFill)
    static let heroPillEdge = Color(uiColor: .separator).opacity(0.4)
    static let heroHairline = Color(uiColor: .separator).opacity(0.55)
    static let heroTextMuted = Color(uiColor: .secondaryLabel)
    static let heroTextFaint = Color(uiColor: .tertiaryLabel)
    static let heroIncome = Color.dynamic(light: 0x2C755B, dark: 0x83C4A5)
    static let heroExpense = Color.dynamic(light: 0xA65555, dark: 0xDAA0A0)

    /// Shadows are intentionally absent from content surfaces in the new system.
    static let cardShadow = Color.clear

    static let glassEdge = LinearGradient(
        colors: [
            Color.white.opacity(0.76),
            Color.white.opacity(0.10),
            Color.white.opacity(0.34)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Graphite → grey → emerald tonal ramp. Category colours remain in the data
    /// model but never paint charts or card backgrounds.
    static let chartColors: [Color] = [
        Color.dynamic(light: 0x101112, dark: 0xF0F0ED),
        Color.dynamic(light: 0x2F7A66, dark: 0x8ACAB8),
        Color.dynamic(light: 0x8C8F91, dark: 0x9DA0A2),
        Color.dynamic(light: 0x3C4042, dark: 0x6B6F72),
        Color.dynamic(light: 0xC2C4C2, dark: 0x4A4D50),
        Color.dynamic(light: 0xDADBD8, dark: 0x35383B)
    ]

    static func chartColor(at index: Int) -> Color {
        chartColors[index % chartColors.count]
    }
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
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 40
}

/// The single 4 pt spacing scale used by pages and shared components.
enum FinFlowLayout {
    static let pageHorizontal: CGFloat = 20
    static let moduleSpacing: CGFloat = 28
    static let groupSpacing: CGFloat = 14
    static let tightSpacing: CGFloat = 8
    static let microSpacing: CGFloat = 4

    static let navigationHeight: CGFloat = 64
    static let navigationSpacing: CGFloat = 12
    static let navigationBottomGap: CGFloat = 10
    /// Extra breathing room at the end of every scrollable page so the last
    /// row, order button or footnote never sits under the floating navigation.
    static let contentBottomInset: CGFloat = navigationHeight + navigationBottomGap + 22
    static let addButtonDiameter: CGFloat = 60
    /// A standalone iOS 26 UITabBar draws its glass capsule inside internal
    /// horizontal insets. Render it slightly wider than its HStack slot so the
    /// visible capsule uses the space left of the add button instead of
    /// crowding four tabs into a narrow capsule.
    static let tabBarGlassOverflow: CGFloat = 24
    /// Optical compensation: the native UITabBar draws its glass capsule above
    /// the vertical centre of its 64 pt frame. Measured on device and simulator,
    /// a 6 pt lift left the circle ~4 pt low; 10 pt puts both centres on a line.
    static let addButtonOpticalLift: CGFloat = 10
    static let topBarHeight: CGFloat = 56
    static let rowIconSize: CGFloat = 28
}

enum FinFlowRadius {
    static let container: CGFloat = 28
    static let control: CGFloat = 14
    // Compatibility aliases used by shared components and sheets.
    static let largeCard: CGFloat = 28
    static let card: CGFloat = 24
    static let compactCard: CGFloat = 16
    static let input: CGFloat = 14
    static let tile: CGFloat = 14
    static let chip: CGFloat = 14
}

enum FinFlowFont {
    // San Francisco semantic text styles scale with Dynamic Type. Figures use
    // `.monospacedDigit()` at the call site so numbers stay aligned while text
    // still honours the user's preferred content size.
    static let amountHero = Font.system(.largeTitle, design: .default, weight: .semibold)
    static let amountLarge = Font.system(.title, design: .default, weight: .semibold)
    static let title = Font.system(.title2, design: .default, weight: .semibold)
    static let body = Font.system(.subheadline, design: .default, weight: .regular)
    static let caption = Font.system(.footnote, design: .default, weight: .regular)
    static let label = Font.system(.subheadline, design: .default, weight: .medium)
    static let strong = Font.system(.subheadline, design: .default, weight: .semibold)
    static let micro = Font.system(.caption2, design: .default, weight: .medium)

    // Names kept for existing shared views.
    static let pageTitle = title
    static let sectionTitle = title
    static let cardTitle = label
    static let eyebrow = Font.system(.caption, design: .default, weight: .medium)
}

enum FinFlowMotion {
    static let quick = Animation.spring(response: 0.24, dampingFraction: 0.88)
    static let selection = Animation.spring(response: 0.34, dampingFraction: 0.86)
    static let value = Animation.snappy(duration: 0.26)
    /// Tactile press/release used on interactive controls, with restrained overshoot.
    static let bouncy = Animation.spring(response: 0.28, dampingFraction: 0.68)
    /// High-damping morph for a compact budget row that expands into a panel.
    static let fluid = Animation.spring(response: 0.52, dampingFraction: 0.88)
    /// Drawer release: springy anchor with a little inertia.
    static let drawer = Animation.interpolatingSpring(stiffness: 280, damping: 28)
}

enum FinFlowAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "跟随系统"
        case .light: "浅色"
        case .dark: "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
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
