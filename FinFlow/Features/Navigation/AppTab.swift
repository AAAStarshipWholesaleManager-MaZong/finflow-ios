import Foundation

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home
    case transactions
    case statistics
    case profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: "首页"
        case .transactions: "账单"
        case .statistics: "统计"
        case .profile: "我的"
        }
    }

    var symbolName: String {
        switch self {
        case .home: "house"
        case .transactions: "list.bullet.rectangle"
        case .statistics: "chart.pie"
        case .profile: "person"
        }
    }

    var selectedSymbolName: String {
        switch self {
        case .home: "house.fill"
        case .transactions: "list.bullet.rectangle.fill"
        case .statistics: "chart.pie.fill"
        case .profile: "person.fill"
        }
    }
}
