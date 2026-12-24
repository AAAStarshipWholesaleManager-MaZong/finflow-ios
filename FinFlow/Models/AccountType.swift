import Foundation

enum AccountType: String, Codable, CaseIterable, Identifiable {
    case cash
    case debitCard
    case bankCard
    case wechat
    case alipay
    case paypal
    case creditCard
    case investment
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cash: "现金"
        case .debitCard: "储蓄卡"
        case .bankCard: "银行卡"
        case .wechat: "微信支付"
        case .alipay: "支付宝"
        case .paypal: "PayPal"
        case .creditCard: "信用卡"
        case .investment: "投资账户"
        case .custom: "自定义账户"
        }
    }

    var symbolName: String {
        switch self {
        case .cash: "banknote.fill"
        case .debitCard: "creditcard.fill"
        case .bankCard: "building.columns.fill"
        case .wechat: "message.fill"
        case .alipay: "yensign.circle.fill"
        case .paypal: "p.circle.fill"
        case .creditCard: "creditcard"
        case .investment: "chart.line.uptrend.xyaxis"
        case .custom: "wallet.pass.fill"
        }
    }
}
