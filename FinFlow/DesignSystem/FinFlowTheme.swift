import SwiftUI
import UIKit

// MARK: - Colour

/// FinFlow Global 2.0 — BLACK EDITION.
/// Cold graphite neutrals, vivid emerald/electric blue/glacier cyan accents and
/// separately designed light/dark surfaces. All colour decisions live here.
enum FinFlowColor {
    static let background = Color.dynamic(light: 0xF4F6F8, dark: 0x090C10)
    static let groupedBackground = Color.dynamic(light: 0xF4F6F8, dark: 0x090C10)
    static let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x14191F)
    static let groupedSurface = Color.dynamic(light: 0xFFFFFF, dark: 0x14191F)
    static let surfaceElevated = Color.dynamic(light: 0xFFFFFF, dark: 0x1D242C)
    static let surfaceMuted = Color.dynamic(light: 0xEEF2F6, dark: 0x1D242C)

    static let ink = Color.dynamic(light: 0x11151A, dark: 0xF5F7FA)
    static let textSecondary = Color.dynamic(light: 0x6F7984, dark: 0xAAB4C0)
    static let textTertiary = Color.dynamic(light: 0x9AA4AE, dark: 0x76818D)
    static let hairline = Color.dynamic(light: 0xE3E8ED, dark: 0x2A323C)

    /// Obsidian brand black in light mode; warm-free ivory action in dark mode.
    static let brand = Color.dynamic(light: 0x0B0D12, dark: 0xF5F7FA)
    static let onBrand = Color.dynamic(light: 0xFFFFFF, dark: 0x0B0D12)
    static let brandSecondary = Color.dynamic(light: 0x00A98B, dark: 0x3BC8AA)
    /// Vivid emerald tuned for readable links and positive figures.
    static let brandInk = Color.dynamic(light: 0x07876A, dark: 0x00DCA7)
    static let navy = brand
    static let neutralAccent = Color.dynamic(light: 0x4D5864, dark: 0xC6D0DA)

    // Vivid semantic data colours shared by text and charts.
    static let income = Color.dynamic(light: 0x0B8A6B, dark: 0x00DCA7)
    static let expense = Color.dynamic(light: 0xC9465A, dark: 0xFF8697)
    static let transfer = Color.dynamic(light: 0x2463D4, dark: 0x6FA8FF)
    static let warning = Color.dynamic(light: 0xB87912, dark: 0xFFB85C)

    // Obsidian metallic card art for the Home asset card. It stays dark in both
    // appearances; the vivid accents come from emerald / cyan / electric blue.
    static let heroCardTop = Color.dynamic(light: 0x1B2430, dark: 0x1C2733)
    static let heroCardBottom = Color.dynamic(light: 0x0B0D12, dark: 0x090C10)
    static let heroCardInk = Color(hex: 0xF5F7FA)
    static let heroCardSecondary = Color(hex: 0xB7C2CE)
    static let heroCardIncome = Color(hex: 0x00E3B0)
    static let heroCardExpense = Color(hex: 0xFF8A99)
    static let heroCardAccent = Color(hex: 0x25C8ED)

    // Vivid brand palette tokens for graphics (not body text on white).
    static let vividEmerald = Color.dynamic(light: 0x00C995, dark: 0x00DCA7)
    static let electricBlue = Color.dynamic(light: 0x3478F6, dark: 0x6C9FFF)
    static let glacierCyan = Color.dynamic(light: 0x25C8ED, dark: 0x5AD9F5)
    static let coralRed = Color.dynamic(light: 0xFF657A, dark: 0xFF8798)
    static let crystalViolet = Color.dynamic(light: 0x9A70FF, dark: 0xB597FF)
    static let energyOrange = Color.dynamic(light: 0xFFAD42, dark: 0xFFC069)
    static let deepBlue = Color.dynamic(light: 0x2A57D6, dark: 0x7EA6FF)
    static let rose = Color.dynamic(light: 0xFF5C9A, dark: 0xFF8CBF)

    static let segmentedTrack = Color.dynamic(light: 0xE8EDF2, dark: 0x1D242C)
    static let segmentedThumb = Color.dynamic(light: 0xFFFFFF, dark: 0x2A333D)

    // Content placed on older navy hero surfaces: source-compatible neutral roles.
    static let heroPill = Color(uiColor: .tertiarySystemFill)
    static let heroPillEdge = Color(uiColor: .separator).opacity(0.4)
    static let heroHairline = Color(uiColor: .separator).opacity(0.55)
    static let heroTextMuted = Color(uiColor: .secondaryLabel)
    static let heroTextFaint = Color(uiColor: .tertiaryLabel)
    static let heroIncome = Color.dynamic(light: 0x0B8A6B, dark: 0x00DCA7)
    static let heroExpense = Color.dynamic(light: 0xC9465A, dark: 0xFF8697)

    /// Shadows are intentionally absent from light content surfaces.
    static let cardShadow = Color.clear

    static let glassEdge = LinearGradient(
        colors: [
            Color.white.opacity(0.72),
            Color.white.opacity(0.08),
            Color(hex: 0x8FD8FF).opacity(0.30)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Data chart accents: emerald / coral / electric blue / cyan / violet / orange.
    static let chartPrimary = Color.dynamic(light: 0x00B889, dark: 0x00E0AB)
    static let chartExpense = Color.dynamic(light: 0xFF657A, dark: 0xFF8E9E)
    static let chartNeutral = Color.dynamic(light: 0x5E6B7A, dark: 0x9BAABD)
    static let chartSecondary = crystalViolet
    static let chartTertiary = energyOrange
    static let chartSlate = electricBlue

    /// Vivid categorical scale for donut/legend slices. Category colours are
    /// resolved globally from category names elsewhere; this is the fallback
    /// scale for unlabelled series.
    static let chartColors: [Color] = [
        vividEmerald,
        coralRed,
        energyOrange,
        electricBlue,
        crystalViolet,
        rose,
        deepBlue,
        glacierCyan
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
    /// FinFlow Black Edition elastic motion tokens.
    static let gentleSpring = Animation.spring(response: 0.42, dampingFraction: 0.78, blendDuration: 0.10)
    static let responsiveSpring = Animation.spring(response: 0.30, dampingFraction: 0.82, blendDuration: 0.08)
    static let elasticSpring = Animation.spring(response: 0.42, dampingFraction: 0.70, blendDuration: 0.10)
    static let cardExpandSpring = Animation.spring(response: 0.46, dampingFraction: 0.82, blendDuration: 0.10)
    static let quickPress = Animation.spring(response: 0.22, dampingFraction: 0.84, blendDuration: 0.06)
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
