import Observation
import SwiftUI

/// Scroll state shared between the large header, its fading subtitle and the
/// compact blurred bar. Only the small views that read a property re-render, so
/// scrolling never re-evaluates the whole page.
@Observable
final class FFCollapsibleScrollState {
    var offset: CGFloat = 0
    var isCompactVisible = false

    /// Subtitle opacity is tied linearly to the first 30 pt of scroll.
    var subtitleOpacity: Double {
        let fadeDistance: CGFloat = 30
        let value = 1 - max(offset, 0) / fadeDistance
        return Double(min(max(value, 0), 1))
    }

    func update(offset newOffset: CGFloat) {
        let clamped = max(newOffset, 0)
        if offset != clamped {
            offset = clamped
        }
        // Hysteresis keeps the compact bar from flickering around the threshold.
        let shouldShowCompact = isCompactVisible ? clamped > 16 : clamped > 30
        if shouldShowCompact != isCompactVisible {
            isCompactVisible = shouldShowCompact
        }
    }
}

private let ffCollapsibleScrollSpace = "finflow.collapsible.scroll"

/// The large, scrolling header used on every primary tab.
///
/// Props: `title`, `subtitle`, optional leading/trailing views and an optional
/// accessibility identifier for the title. It scrolls away with the page content
/// while `FFCollapsibleCompactBar` fades in on the fixed overlay.
struct FFCollapsibleHeader<Leading: View, Trailing: View>: View {
    let title: String
    let subtitle: String?
    let state: FFCollapsibleScrollState
    let leading: Leading
    let trailing: Trailing
    var titleAccessibilityID: String? = nil

    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 32

    var body: some View {
        HStack(alignment: .center, spacing: FinFlowLayout.groupSpacing) {
            leading

            VStack(alignment: .leading, spacing: 2) {
                titleText
                if let subtitle {
                    FFCollapsibleSubtitle(text: subtitle, state: state)
                }
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)
            trailing
        }
        .padding(.top, FinFlowLayout.microSpacing)
        .padding(.bottom, FinFlowLayout.microSpacing)
    }

    private var titleText: some View {
        Text(title)
            .font(.system(size: titleSize, weight: .bold))
            .foregroundStyle(FinFlowColor.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .accessibilityAddTraits(.isHeader)
            .modifier(FFOptionalAccessibilityIdentifier(identifier: titleAccessibilityID))
    }
}

private struct FFOptionalAccessibilityIdentifier: ViewModifier {
    let identifier: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

private struct FFCollapsibleSubtitle: View {
    let text: String
    let state: FFCollapsibleScrollState

    var body: some View {
        let opacity = state.subtitleOpacity
        Text(text)
            .font(FinFlowFont.caption)
            .foregroundStyle(FinFlowColor.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .opacity(opacity)
            .accessibilityHidden(opacity < 0.2)
    }
}

/// Fixed compact top bar: 56 pt title area, blurred warm material, 17 pt title.
/// It fades in/out over 200 ms with cubic-bezier(0.2, 0, 0, 1) and never takes
/// part in scroll layout, so showing it cannot cause a layout jump.
private struct FFCollapsibleCompactBar: View {
    let title: String
    let state: FFCollapsibleScrollState

    @ScaledMetric(relativeTo: .headline) private var titleSize: CGFloat = 17

    var body: some View {
        let visible = state.isCompactVisible

        HStack(spacing: 0) {
            Text(title)
                .font(.system(size: titleSize, weight: .semibold))
                .foregroundStyle(FinFlowColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, FinFlowLayout.pageHorizontal)
        .frame(height: FinFlowLayout.compactHeaderHeight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                FinFlowColor.background.opacity(0.66)
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Rectangle()
                        .fill(FinFlowColor.hairline)
                        .frame(height: 0.5)
                }
            }
            .ignoresSafeArea(edges: .top)
        }
        .opacity(visible ? 1 : 0)
        .animation(FinFlowMotion.header, value: visible)
        .allowsHitTesting(false)
        .accessibilityHidden(!visible)
    }
}

/// Shared page frame for the four primary tabs:
/// fixed outer container → inner ScrollView tracking its own scroll offset →
/// large header inside the scroll content → compact blurred bar fixed on top.
struct FFCollapsiblePage<Content: View, Leading: View, Trailing: View>: View {
    let title: String
    let subtitle: String?
    let titleAccessibilityID: String?
    let contentSpacing: CGFloat
    let leading: Leading
    let trailing: Trailing
    let content: Content

    @State private var headerState = FFCollapsibleScrollState()

    init(
        title: String,
        subtitle: String? = nil,
        titleAccessibilityID: String? = nil,
        contentSpacing: CGFloat = FinFlowLayout.moduleSpacing,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.titleAccessibilityID = titleAccessibilityID
        self.contentSpacing = contentSpacing
        self.leading = leading()
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .top) {
            FinFlowBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: contentSpacing) {
                    FFCollapsibleHeader(
                        title: title,
                        subtitle: subtitle,
                        state: headerState,
                        leading: leading,
                        trailing: trailing,
                        titleAccessibilityID: titleAccessibilityID
                    )
                    content
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.microSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
                .background(FFLegacyScrollOffsetReader())
            }
            .coordinateSpace(name: ffCollapsibleScrollSpace)
            .modifier(FFCollapsibleScrollModifier(state: headerState))
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear
                    .frame(height: FinFlowLayout.contentBottomInset)
                    .accessibilityHidden(true)
            }

            FFCollapsibleCompactBar(title: title, state: headerState)
                .zIndex(1)
        }
    }
}

extension FFCollapsiblePage where Leading == EmptyView, Trailing == EmptyView {
    init(
        title: String,
        subtitle: String? = nil,
        titleAccessibilityID: String? = nil,
        contentSpacing: CGFloat = FinFlowLayout.moduleSpacing,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            title: title,
            subtitle: subtitle,
            titleAccessibilityID: titleAccessibilityID,
            contentSpacing: contentSpacing,
            leading: { EmptyView() },
            trailing: { EmptyView() },
            content: content
        )
    }
}

extension FFCollapsiblePage where Leading == EmptyView {
    init(
        title: String,
        subtitle: String? = nil,
        titleAccessibilityID: String? = nil,
        contentSpacing: CGFloat = FinFlowLayout.moduleSpacing,
        @ViewBuilder trailing: () -> Trailing,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            title: title,
            subtitle: subtitle,
            titleAccessibilityID: titleAccessibilityID,
            contentSpacing: contentSpacing,
            leading: { EmptyView() },
            trailing: trailing,
            content: content
        )
    }
}

// MARK: - Scroll tracking

private struct FFCollapsibleScrollModifier: ViewModifier {
    let state: FFCollapsibleScrollState

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            // iOS 18+: read the inner ScrollView's own content offset directly.
            content.onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, newOffset in
                state.update(offset: newOffset)
            }
        } else {
            // iOS 17 fallback: geometry preference relative to the inner scroll view.
            content.onPreferenceChange(FFCollapsibleLegacyOffsetKey.self) { minY in
                state.update(offset: -minY)
            }
        }
    }
}

private struct FFCollapsibleLegacyOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct FFLegacyScrollOffsetReader: View {
    @ViewBuilder
    var body: some View {
        if #available(iOS 18.0, *) {
            Color.clear
        } else {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: FFCollapsibleLegacyOffsetKey.self,
                    value: proxy.frame(in: .named(ffCollapsibleScrollSpace)).minY
                )
            }
        }
    }
}
