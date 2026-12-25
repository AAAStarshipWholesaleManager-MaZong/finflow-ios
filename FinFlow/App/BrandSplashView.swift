import SwiftUI

/// Minimal launch veil shown after the system launch screen. It fades out
/// quickly and never blocks interaction once dismissed.
struct BrandSplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color(hex: 0x090C10)
                .ignoresSafeArea()

            VStack(spacing: FinFlowLayout.groupSpacing) {
                Image("LaunchMark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 88, height: 88)
                    .accessibilityHidden(true)

                Text("FinFlow")
                    .font(.system(size: 26, weight: .semibold, design: .default))
                    .foregroundStyle(.white)
            }
            .opacity(appeared ? 1 : 0)
            .scaleEffect(appeared ? 1 : 0.97)
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.45)) {
                appeared = true
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
