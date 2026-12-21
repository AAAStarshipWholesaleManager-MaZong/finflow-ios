import SwiftUI

/// The single place where FinFlow opts into Apple's Liquid Glass.
///
/// - iOS 26+: uses the system `.glassEffect` material, rendered by the system.
/// - iOS 17–25: uses a system material plus a restrained edge highlight as a fallback.
/// - Reduce Transparency: uses an opaque surface so text remains readable.
struct FinFlowGlassModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let interactive: Bool

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(FinFlowColor.surface, in: shape)
                .overlay(shape.strokeBorder(FinFlowColor.hairline, lineWidth: 1))
                .shadow(color: FinFlowColor.cardShadow, radius: 16, x: 0, y: 8)
        } else if #available(iOS 26.0, *) {
            content.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(FinFlowColor.glassEdge, lineWidth: 0.8))
                .shadow(color: Color.black.opacity(0.10), radius: 18, x: 0, y: 10)
        }
    }
}

extension View {
    /// Applies native Liquid Glass on iOS 26 and a system-material fallback below it.
    func ffGlass<S: InsettableShape>(
        in shape: S,
        interactive: Bool = false
    ) -> some View {
        modifier(FinFlowGlassModifier(shape: shape, interactive: interactive))
    }

    /// Canonical glass shapes. Use these instead of ad-hoc white opacity surfaces.
    func ffGlassContainer(interactive: Bool = false) -> some View {
        ffGlass(
            in: RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous),
            interactive: interactive
        )
    }

    func ffGlassCapsule(interactive: Bool = false) -> some View {
        ffGlass(in: Capsule(style: .continuous), interactive: interactive)
    }

    func ffGlassCircle(interactive: Bool = false) -> some View {
        ffGlass(in: Circle(), interactive: interactive)
    }

    /// Standard FinFlow content card. Content cards are deliberately not glass.
    func ffCard(
        radius: CGFloat = FinFlowRadius.container,
        padding: CGFloat = FinFlowSpacing.md
    ) -> some View {
        self
            .padding(padding)
            .background(
                FinFlowColor.surface,
                in: RoundedRectangle(cornerRadius: radius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(FinFlowColor.hairline.opacity(0.78), lineWidth: 0.8)
            )
            .shadow(color: FinFlowColor.cardShadow, radius: 18, x: 0, y: 8)
    }

    /// Borderless-feeling white input block used inside the add-entry sheet.
    func ffInputCard(radius: CGFloat = FinFlowRadius.input) -> some View {
        self
            .background(
                FinFlowColor.surface,
                in: RoundedRectangle(cornerRadius: radius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(FinFlowColor.hairline.opacity(0.85), lineWidth: 0.8)
            )
    }
}

/// Groups native glass effects so the system can render and morph them together.
/// On systems without the iOS 26 API, the content is laid out unchanged.
struct FinFlowGlassGroup<Content: View>: View {
    let spacing: CGFloat
    let content: Content

    init(spacing: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}
