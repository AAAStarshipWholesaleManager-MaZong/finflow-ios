import SwiftUI
import WidgetKit

@main
struct FinFlowWidgetsBundle: WidgetBundle {
    var body: some Widget {
        FinFlowSummaryWidget()
        FinFlowLiveActivityWidget()
    }
}
