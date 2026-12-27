import ActivityKit
import Foundation

enum FinFlowActivityPhase: String, Codable, Hashable {
    case success
    case pending
    case duplicate
}

/// Shared Live Activity attributes for the lightweight "recorded / pending"
/// feedback after an automatic entry. The activity is a display-only surface;
/// it never collects data and has no deep link that mutates anything.
struct FinFlowRecordActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var subtitle: String
        var amountText: String
        var phase: FinFlowActivityPhase
    }

    var sourceLabel: String
}
