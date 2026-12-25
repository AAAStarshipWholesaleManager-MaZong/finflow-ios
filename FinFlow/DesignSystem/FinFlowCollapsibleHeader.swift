import SwiftUI

/// Shared page frame for the four primary tabs.
///
/// The old collapsing title and compact blurred bar have been removed. Pages
/// now begin directly with their own content; where a tab still needs utility
/// controls, those controls are part of the content and scroll with it.
struct FFHeaderlessPage<Content: View>: View {
    let contentSpacing: CGFloat
    let content: Content

    init(
        contentSpacing: CGFloat = FinFlowLayout.moduleSpacing,
        @ViewBuilder content: () -> Content
    ) {
        self.contentSpacing = contentSpacing
        self.content = content()
    }

    var body: some View {
        ZStack {
            FinFlowBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: contentSpacing) {
                    content
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.microSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Clearance above the floating navigation. The bar itself is a
                // root safe-area inset and shows the page content through glass.
                Color.clear
                    .frame(height: FinFlowLayout.contentBottomInset)
                    .accessibilityHidden(true)
            }
        }
    }
}
