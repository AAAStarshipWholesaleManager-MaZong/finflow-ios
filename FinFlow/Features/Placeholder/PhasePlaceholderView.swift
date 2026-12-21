import SwiftUI

/// Honest placeholder for tab slots whose full modules land in later phases.
/// It contains no fake charts, fake balances or inactive action controls.
struct PhasePlaceholderView: View {
    let title: String
    let symbol: String
    let message: String

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowBackground()

                VStack(spacing: FinFlowLayout.moduleSpacing) {
                    Spacer()

                    ZStack {
                        Circle()
                            .fill(FinFlowColor.surface)
                            .shadow(color: FinFlowColor.cardShadow, radius: 20, x: 0, y: 10)
                        Circle()
                            .strokeBorder(FinFlowColor.hairline.opacity(0.8), lineWidth: 0.8)
                        Image(systemName: symbol)
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(FinFlowColor.brandInk)
                    }
                    .frame(width: 76, height: 76)

                    Text(title)
                        .font(FinFlowFont.title)
                        .foregroundStyle(FinFlowColor.ink)

                    Text(message)
                        .font(FinFlowFont.body)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("下一阶段")
                        .font(FinFlowFont.caption)
                        .tracking(1.2)
                        .foregroundStyle(FinFlowColor.brandInk)
                        .padding(.horizontal, FinFlowLayout.groupSpacing)
                        .padding(.vertical, FinFlowLayout.tightSpacing)
                        .background(Capsule().fill(FinFlowColor.brand.opacity(0.10)))

                    Spacer()
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
