import SwiftUI

struct FinFlowSheetHeader: View {
    let title: String
    let subtitle: String?
    let closeAccessibilityLabel: String
    let onClose: () -> Void

    init(
        title: String,
        subtitle: String? = nil,
        closeAccessibilityLabel: String = "关闭",
        onClose: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.closeAccessibilityLabel = closeAccessibilityLabel
        self.onClose = onClose
    }

    var body: some View {
        HStack(alignment: .top, spacing: FinFlowLayout.groupSpacing) {
            VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                Text(LocalizedStringKey(title))
                    .font(FinFlowFont.title)
                    .foregroundStyle(FinFlowColor.ink)
            }

            Spacer(minLength: 8)

            GlassCircleIconButton(
                systemName: "xmark",
                accessibilityLabel: closeAccessibilityLabel,
                action: onClose
            )
        }
    }
}
