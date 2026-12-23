import SwiftUI
import UIKit

// MARK: - Colour

/// One neutral ramp, three text roles and a single low-saturation emerald accent.
/// Surfaces defer to the system semantic colours so light and dark mode are each
/// designed by iOS rather than being inverted copies.
enum FinFlowColor {
    static let background = Color(uiColor: .systemBackground)
    static let groupedBackground = Color(uiColor: .systemGroupedBackground)
    static let surface = Color(uiColor: .secondarySystemBackground)
    static let groupedSurface = Color(uiColor: .secondarySystemGroupedBackground)
    static let surfaceElevated = Color(uiColor: .systemBackground)
    static let surfaceMuted = Color(uiColor: .tertiarySystemFill)

    static let ink = Color(uiColor: .label)
    static let textSecondary = Color(uiColor: .secondaryLabel)
    static let textTertiary = Color(uiColor: .tertiaryLabel)
    static let hairline = Color(uiColor: .separator).opacity(0.55)

    static let brand = Color.dynamic(light: 0x1F6F60, dark: 0x72BFAE)
    static let brandSecondary = Color.dynamic(light: 0x7EA79D, dark: 0x5A8D82)
    static let brandInk = Color.dynamic(light: 0x1A6154, dark: 0x8AD3C2)
    /// Quiet ink for legacy decorative surfaces; not used on the new Home hero.
    static let navy = Color.dynamic(light: 0x1F2E2A, dark: 0x9FB7B1)
    static let neutralAccent = Color.dynamic(light: 0x4E5B57, dark: 0xA5B4B0)

    // Semantic tints stay desaturated so they read as data, not alerts.
    static let income = Color.dynamic(light: 0x2C755B, dark: 0x83C4A5)
    static let expense = Color.dynamic(light: 0xA65555, dark: 0xDAA0A0)
    static let transfer = Color.dynamic(light: 0x586A86, dark: 0x97A8C2)
    static let warning = Color.dynamic(light: 0x9A6B29, dark: 0xD3AB69)

    static let segmentedTrack = Color(uiColor: .tertiarySystemFill)
    static let segmentedThumb = Color(uiColor: .systemBackground)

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

    /// Muted tonal chart ramp: emerald, grey-green, warm stone and neutral.
    /// Category colours remain in the data model but no longer paint the charts.
    static let chartColors: [Color] = [
        Color.dynamic(light: 0x1F6F60, dark: 0x72BFAE),
        Color.dynamic(light: 0x7E9F98, dark: 0x5B7F78),
        Color.dynamic(light: 0xB19B84, dark: 0x8C7864),
        Color.dynamic(light: 0x98A3AE, dark: 0x6F7B88),
        Color.dynamic(light: 0xC3BCB2, dark: 0x7C766E),
        Color(uiColor: .tertiaryLabel)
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
    static let moduleSpacing: CGFloat = 24
    static let groupSpacing: CGFloat = 12
    static let tightSpacing: CGFloat = 8
    static let microSpacing: CGFloat = 4

    static let navigationHeight: CGFloat = 64
    static let navigationSpacing: CGFloat = 12
    static let navigationBottomGap: CGFloat = 6
    /// Clear bottom inset for scrollable pages so their final row clears the
    /// navigation capsule. `RootView` places the real bar via `safeAreaInset`.
    static let contentBottomInset: CGFloat = navigationHeight + navigationBottomGap + 8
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
    static let container: CGFloat = 20
    static let control: CGFloat = 12
    // Compatibility aliases used by shared components and sheets.
    static let largeCard: CGFloat = 20
    static let card: CGFloat = 16
    static let compactCard: CGFloat = 12
    static let input: CGFloat = 12
    static let tile: CGFloat = 12
    static let chip: CGFloat = 12
}

enum FinFlowFont {
    // San Francisco (default design): financial figures are tabular, not rounded.
    static let amountHero = Font.system(size: 40, weight: .semibold)
    static let amountLarge = Font.system(size: 34, weight: .semibold)
    static let title = Font.system(size: 22, weight: .semibold)
    static let body = Font.system(size: 15, weight: .regular)
    static let caption = Font.system(size: 13, weight: .regular)
    static let label = Font.system(size: 15, weight: .medium)
    static let strong = Font.system(size: 15, weight: .semibold)
    static let micro = Font.system(size: 11, weight: .medium)

    // Names kept for existing shared views.
    static let pageTitle = title
    static let sectionTitle = title
    static let cardTitle = label
    static let eyebrow = Font.system(size: 12, weight: .medium)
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
