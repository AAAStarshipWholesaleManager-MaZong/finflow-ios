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
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(FinFlowColor.ink)

                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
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
