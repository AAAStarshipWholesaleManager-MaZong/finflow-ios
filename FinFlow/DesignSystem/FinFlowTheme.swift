import SwiftUI
import UIKit

// MARK: - Colour

/// One neutral ramp, three text roles and a single low-saturation emerald accent.
/// Surfaces defer to the system semantic colours so light and dark mode are each
/// designed by iOS rather than being inverted copies.
enum FinFlowColor {
    // FinFlow Elegant Black: warm paper in light mode, soft charcoal (never pure
    // black) in dark mode. Warm ivory replaces stark white for a calmer material.
    static let background = Color.dynamic(light: 0xF6F4EF, dark: 0x171512)
    static let groupedBackground = Color.dynamic(light: 0xF6F4EF, dark: 0x171512)
    static let surface = Color.dynamic(light: 0xFFFDF8, dark: 0x211E1A)
    static let groupedSurface = Color.dynamic(light: 0xFFFDF8, dark: 0x211E1A)
    static let surfaceElevated = Color.dynamic(light: 0xFFFFFF, dark: 0x2A2621)
    static let surfaceMuted = Color.dynamic(light: 0xECE8DF, dark: 0x2E2A24)

    static let ink = Color.dynamic(light: 0x22211F, dark: 0xF1ECE2)
    static let textSecondary = Color.dynamic(light: 0x7C7872, dark: 0xABA59B)
    static let textTertiary = Color.dynamic(light: 0xA6A29A, dark: 0x777168)
    static let hairline = Color.dynamic(light: 0xE6E1D8, dark: 0x34302A)

    /// Primary control fill. In dark mode the primary action flips to warm ivory,
    /// keeping the elegant black/ivory contrast without pure-black surfaces.
    static let brand = Color.dynamic(light: 0x22211F, dark: 0xEFEAE0)
    static let onBrand = Color.dynamic(light: 0xFDFBF6, dark: 0x22211F)
    static let brandSecondary = Color.dynamic(light: 0x8A9F99, dark: 0x5F7C75)
    /// Low-saturation emerald used for links, positive accents and selection.
    static let brandInk = Color.dynamic(light: 0x3A7767, dark: 0x8BC5B5)
    static let navy = brand
    static let neutralAccent = Color.dynamic(light: 0x55524D, dark: 0xB9B3A9)

    // Unified data palette: income/expense are shared by text and charts so every
    // screen reads from the same emerald/clay/graphite scale.
    static let income = Color.dynamic(light: 0x3F7C65, dark: 0x8DC4AF)
    static let expense = Color.dynamic(light: 0xA56B62, dark: 0xD8A9A1)
    static let transfer = Color.dynamic(light: 0x5C6B7F, dark: 0x98A9BD)
    static let warning = Color.dynamic(light: 0xA77B45, dark: 0xD4B079)

    // Deep warm-charcoal card used for the Home balance hero. It stays dark in
    // both appearances, but is lifted from the canvas with an ivory hairline.
    static let heroCardTop = Color.dynamic(light: 0x2F2A25, dark: 0x332E27)
    static let heroCardBottom = Color.dynamic(light: 0x171512, dark: 0x1D1A16)
    static let heroCardInk = Color.dynamic(light: 0xF4EFE5, dark: 0xF4EFE5)
    static let heroCardSecondary = Color.dynamic(light: 0xBBB3A6, dark: 0xC9C1B3)
    static let heroCardIncome = Color.dynamic(light: 0x9ACDBC, dark: 0x9ACDBC)
    static let heroCardExpense = Color.dynamic(light: 0xDDA8A2, dark: 0xDDA8A2)
    static let heroCardAccent = Color.dynamic(light: 0x8BC5B3, dark: 0x8BC5B3)

    static let segmentedTrack = Color.dynamic(light: 0xECE8DF, dark: 0x2E2A24)
    static let segmentedThumb = Color.dynamic(light: 0xFFFDF8, dark: 0x3A3631)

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

    /// One chart palette for the whole app: emerald (income), clay (expense),
    /// graphite (neutral) and warm greys. No chart uses a raw category rainbow.
    static let chartPrimary = income
    static let chartExpense = expense
    static let chartNeutral = Color.dynamic(light: 0x8E8172, dark: 0xC1B5A5)
    static let chartSecondary = Color.dynamic(light: 0x80627F, dark: 0xBBA5BB)
    static let chartTertiary = Color.dynamic(light: 0x9A7B45, dark: 0xD3B585)
    static let chartSlate = Color.dynamic(light: 0x4E6A86, dark: 0x9BB2C8)

    /// Muted categorical scale for donut/legend slices. Every tone has similar
    /// lightness in its appearance, so no slice reads as a pure-black block and
    /// adjacent slices stay distinguishable without a rainbow.
    static let chartColors: [Color] = [
        Color.dynamic(light: 0x2F6F5E, dark: 0x7FB8A8), // deep emerald
        Color.dynamic(light: 0xB5675A, dark: 0xD9A79F), // muted clay
        Color.dynamic(light: 0x9A7B45, dark: 0xD3B585), // ochre
        Color.dynamic(light: 0x4E6A86, dark: 0x9BB2C8), // dusty blue
        Color.dynamic(light: 0x80627F, dark: 0xBBA5BB), // muted plum
        Color.dynamic(light: 0x74795A, dark: 0xB4B99A), // olive
        Color.dynamic(light: 0x8E8172, dark: 0xC1B5A5), // warm taupe
        Color.dynamic(light: 0x5F7A7C, dark: 0xA1BCBE)  // teal grey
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
    /// Extra breathing room above the navigation. The bottom bar itself is a
    /// root safe-area inset, so pages only add this small clearance on top.
    static let contentBottomInset: CGFloat = 24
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
