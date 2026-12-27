import Observation
import SwiftUI

// MARK: - Continuous brand mark across launch, auth, Face ID and unlock

/// Stage of the shared brand mark. The mark itself is rendered once, at the
/// root, and glides between the placeholders published by each screen.
enum FinFlowBrandStage: Equatable {
    case launch
    case login
    case register
    case verify
    case completeProfile
    case faceID
    case lock
}

/// Observable stage holder. AuthFlowView writes its current step; RootView
/// drives the launch and lock stages and positions the single shared mark.
@Observable
final class FinFlowBrandHandoff {
    var stage: FinFlowBrandStage = .launch
    /// While the unlock reveal owns the window the in-page marks hide so the
    /// reveal's own floating mark is the only copy on screen.
    var hidesMarksForReveal = false

    /// Diameter of the mark inside the launch composition.
    static let launchSize: CGFloat = 124

    /// Diameter for each settled stage. The auth step sizes match the hero
    /// mark so the form layout keeps its rhythm.
    static func size(for stage: FinFlowBrandStage) -> CGFloat {
        switch stage {
        case .launch: 124
        case .login, .register: 184
        case .verify: 104
        case .completeProfile: 112
        case .faceID: 116
        case .lock: 88
        }
    }
}

// MARK: - Anchor preference

/// Location and diameter of a stage's mark placeholder, in window
/// coordinates. Every phase publishes one; RootView renders the single
/// breathing mark at that anchor.
struct BrandMarkAnchor: Equatable {
    var center: CGPoint
    var size: CGFloat
}

struct BrandMarkAnchorKey: PreferenceKey {
    static var defaultValue: BrandMarkAnchor? = nil

    static func reduce(value: inout BrandMarkAnchor?, nextValue: () -> BrandMarkAnchor?) {
        if let next = nextValue() {
            value = next
        }
    }
}

extension View {
    /// Publishes this view's frame centre and the given mark diameter as the
    /// shared mark anchor. Apply to the placeholder space reserved for the
    /// mark; the placeholder itself draws nothing.
    func brandMarkAnchor(_ size: CGFloat) -> some View {
        background(
            GeometryReader { proxy in
                let frame = proxy.frame(in: .global)
                Color.clear.preference(
                    key: BrandMarkAnchorKey.self,
                    value: BrandMarkAnchor(
                        center: CGPoint(x: frame.midX, y: frame.midY),
                        size: size
                    )
                )
            }
        )
    }
}
