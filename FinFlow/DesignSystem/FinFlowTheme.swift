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
    static let brandSecondary = Color.dynamic(light: 0x2F8B78, dark: 0x47A18F)
    /// Vivid emerald used for links, positive accents and selection.
    static let brandInk = Color.dynamic(light: 0x0A7A63, dark: 0x4FDBB3)
    static let navy = brand
    static let neutralAccent = Color.dynamic(light: 0x5A554E, dark: 0xC4BDB2)

    // Unified, more vivid data palette: income/expense are shared by text and
    // charts so every screen reads from the same emerald/vermilion/blue scale.
    static let income = Color.dynamic(light: 0x0B7A4E, dark: 0x4CDDA1)
    static let expense = Color.dynamic(light: 0xC4493C, dark: 0xFF8E7F)
    static let transfer = Color.dynamic(light: 0x2F6BC0, dark: 0x73AEFF)
    static let warning = Color.dynamic(light: 0xA86F09, dark: 0xF0BC5A)

    // Deep warm-charcoal card used for the Home balance hero. It stays dark in
    // both appearances, but is lifted from the canvas with an ivory hairline.
    static let heroCardTop = Color.dynamic(light: 0x2F2A25, dark: 0x332E27)
    static let heroCardBottom = Color.dynamic(light: 0x171512, dark: 0x1D1A16)
    static let heroCardInk = Color.dynamic(light: 0xF4EFE5, dark: 0xF4EFE5)
    static let heroCardSecondary = Color.dynamic(light: 0xBBB3A6, dark: 0xC9C1B3)
    static let heroCardIncome = Color.dynamic(light: 0x86E3C2, dark: 0x86E3C2)
    static let heroCardExpense = Color.dynamic(light: 0xFFA095, dark: 0xFFA095)
    static let heroCardAccent = Color.dynamic(light: 0x7DE3C6, dark: 0x7DE3C6)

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
    static let chartNeutral = Color.dynamic(light: 0x55708C, dark: 0x91B4D8)
    static let chartSecondary = Color.dynamic(light: 0x8E4FA8, dark: 0xCB9AE4)
    static let chartTertiary = Color.dynamic(light: 0xB57C12, dark: 0xE9B45A)
    static let chartSlate = Color.dynamic(light: 0x2F6BC0, dark: 0x73AEFF)

    /// Vivid but cohesive categorical scale for donut/legend slices. Every tone
    /// keeps enough separation from its neighbours without becoming a raw rainbow.
    static let chartColors: [Color] = [
        Color.dynamic(light: 0x0E8A6C, dark: 0x4FDDB6), // emerald
        Color.dynamic(light: 0xD1503E, dark: 0xFF8C76), // vermilion
        Color.dynamic(light: 0xC1861C, dark: 0xEAB45A), // amber
        Color.dynamic(light: 0x2F6FC2, dark: 0x7FB1EF), // blue
        Color.dynamic(light: 0x8B4FAF, dark: 0xC99BE2), // violet
        Color.dynamic(light: 0x6C8F22, dark: 0xACD166), // olive
        Color.dynamic(light: 0xC24F7E, dark: 0xF591BA), // rose
        Color.dynamic(light: 0x1E8589, dark: 0x61CDD0)  // teal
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
    static let compactHeaderHeight: CGFloat = 56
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
    /// Collapsing header compact bar fade: 200 ms, cubic-bezier(0.2, 0, 0, 1).
    static let header = Animation.timingCurve(0.2, 0, 0, 1, duration: 0.2)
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
