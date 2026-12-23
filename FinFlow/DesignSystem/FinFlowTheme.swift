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

    // Slightly desaturated semantic tints so income and expense read as data, not alerts.
    static let income = Color.dynamic(light: 0x2F836B, dark: 0x7CC6A4)
    static let expense = Color.dynamic(light: 0xB85C5C, dark: 0xE4A1A1)
    static let transfer = Color.dynamic(light: 0x6366F1, dark: 0x818CF8)
    static let warning = Color.dynamic(light: 0xF59E0B, dark: 0xFBBF24)

    static let segmentedTrack = Color.dynamic(light: 0xF1F4F8, dark: 0x1B2537)
    static let segmentedThumb = Color.dynamic(light: 0xFFFFFF, dark: 0x273244)

    // Tokens for content placed on the navy hero surface.
    static let heroPill = Color.white.opacity(0.10)
    static let heroPillEdge = Color.white.opacity(0.12)
    static let heroHairline = Color.white.opacity(0.12)
    static let heroTextMuted = Color.white.opacity(0.68)
    static let heroTextFaint = Color.white.opacity(0.56)
    static let heroIncome = Color(hex: 0xA8DCC4)
    static let heroExpense = Color(hex: 0xE6B3B3)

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

/// The single spacing scale used by pages and shared components.
/// Page-level code must use `FinFlowLayout` rather than hard-coded paddings.
enum FinFlowSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 40
}

enum FinFlowLayout {
    static let pageHorizontal: CGFloat = 16
    static let moduleSpacing: CGFloat = 16
    static let groupSpacing: CGFloat = 12
    static let tightSpacing: CGFloat = 8
    static let microSpacing: CGFloat = 4

    static let navigationHeight: CGFloat = 64
    static let navigationSpacing: CGFloat = 12
    static let navigationBottomGap: CGFloat = 6
    /// Clear bottom inset for scrollable pages so their final row clears the
    /// navigation capsule. `RootView` places the real bar via `safeAreaInset`;
    /// NavigationStack children need this explicit scroll-content inset.
    static let contentBottomInset: CGFloat = navigationHeight + navigationBottomGap
    static let addButtonDiameter: CGFloat = 60
    /// A standalone iOS 26 UITabBar draws its glass capsule inside internal
    /// horizontal insets. Render it slightly wider than its HStack slot so the
    /// visible capsule uses the space left of the add button instead of
    /// crowding four tabs into a narrow capsule.
    static let tabBarGlassOverflow: CGFloat = 24
    /// Optical compensation: the native iOS 26 `UITabBar` draws its glass capsule
    /// above the vertical centre of its 64 pt frame. Measured against simulator
    /// captures, a 6 pt lift still left the 60 pt add circle ~4 pt too low, so the
    /// circle is lifted 10 pt to put both visual centres on the same line.
    static let addButtonOpticalLift: CGFloat = 10
    static let topBarHeight: CGFloat = 56
    static let rowIconSize: CGFloat = 42
}

enum FinFlowRadius {
    static let container: CGFloat = 24
    static let control: CGFloat = 16
    // Compatibility aliases for shared components and sheets.
    static let largeCard: CGFloat = container
    static let card: CGFloat = container
    static let compactCard: CGFloat = control
    static let input: CGFloat = control
    static let tile: CGFloat = control
    static let chip: CGFloat = control
}

enum FinFlowFont {
    static let amountLarge = Font.system(size: 34, weight: .bold, design: .rounded)
    static let title = Font.system(size: 20, weight: .semibold)
    static let body = Font.system(size: 15, weight: .regular)
    static let caption = Font.system(size: 12, weight: .medium)
    static let label = Font.system(size: 15, weight: .semibold)

    // Names kept for existing shared views.
    static let pageTitle = title
    static let sectionTitle = title
    static let cardTitle = label
    static let eyebrow = caption
}

enum FinFlowMotion {
    static let quick = Animation.spring(response: 0.26, dampingFraction: 0.84)
    static let selection = Animation.spring(response: 0.36, dampingFraction: 0.82)
    static let value = Animation.snappy(duration: 0.28)
    /// Elastic press/press-release overshoot used by interactive controls.
    static let bouncy = Animation.spring(response: 0.26, dampingFraction: 0.56)
    /// High-damping morph for a capsule that expands into a panel.
    static let fluid = Animation.spring(response: 0.56, dampingFraction: 0.86)
    /// Drawer release: springy anchor with a little inertia.
    static let drawer = Animation.interpolatingSpring(stiffness: 280, damping: 26)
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
