import SwiftUI

extension LedgerEntry {
    var symbolName: String {
        switch self {
        case .transaction(let transaction):
            return transaction.category?.icon ?? "questionmark.circle.fill"
        case .transfer:
            return "arrow.left.arrow.right"
        }
    }

    var tint: Color {
        switch self {
        case .transaction(let transaction):
            return transaction.category.map { Color(hexString: $0.colorHex) } ?? FinFlowColor.textTertiary
        case .transfer:
            return FinFlowColor.transfer
        }
    }

    var title: String {
        switch self {
        case .transaction(let transaction):
            return transaction.displayTitle
        case .transfer:
            return "账户转账"
        }
    }

    var amountSign: MoneySign {
        switch self {
        case .transaction(let transaction):
            return transaction.kind == .income ? .plus : .minus
        case .transfer:
            return .none
        }
    }

    var amountTint: Color {
        switch self {
        case .transaction(let transaction):
            return transaction.kind == .income ? FinFlowColor.income : FinFlowColor.expense
        case .transfer:
            return FinFlowColor.transfer
        }
    }

    func subtitle(now: Date) -> String {
        switch self {
        case .transaction(let transaction):
            let day = FinFlowFormat.relativeDay(transaction.date, now: now)
            let account = transaction.account?.name ?? "日常记账"
            return "\(day) · \(account)"
        case .transfer(let transfer):
            let day = FinFlowFormat.relativeDay(transfer.date, now: now)
            let from = transfer.fromAccount?.name ?? "未关联账户"
            let to = transfer.toAccount?.name ?? "未关联账户"
            return "\(day) · \(from) → \(to)"
        }
    }
}

struct LedgerRow: View {
    let entry: LedgerEntry
    let now: Date

    var body: some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Image(systemName: entry.symbolName)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(entry.kind == .transfer ? FinFlowColor.transfer : FinFlowColor.textSecondary)
                .frame(width: FinFlowLayout.rowIconSize, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                    .lineLimit(1)

                Text(entry.subtitle(now: now))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: FinFlowLayout.tightSpacing)

            MoneyText(
                amount: entry.amount,
                sign: entry.amountSign,
                font: FinFlowFont.strong,
                color: entry.amountTint
            )
            .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}
