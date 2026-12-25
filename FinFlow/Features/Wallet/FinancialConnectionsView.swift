import SwiftData
import SwiftUI

struct FinancialConnectionsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    private var manualCount: Int {
        accounts.filter { $0.providerDisplayName == ManualAccountProvider.manualName }.count
    }

    private var connectedCount: Int {
        accounts.filter { $0.connectionStatus.isConnected }.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                FinFlowSheetHeader(
                    title: "金融连接",
                    closeAccessibilityLabel: "关闭金融连接",
                    onClose: { dismiss() }
                )

                HStack(spacing: FinFlowLayout.groupSpacing) {
                    metric(title: "手动账户", value: "\(manualCount)")
                    metric(title: "真实连接", value: "\(connectedCount)")
                    Spacer()
                }
                .padding(.vertical, FinFlowLayout.tightSpacing)

                VStack(spacing: 0) {
                    ForEach(FinancialProviderCatalog.all) { provider in
                        providerRow(provider)
                        if provider.id != FinancialProviderCatalog.all.last?.id {
                            FinFlowDivider()
                                .padding(.leading, 48)
                        }
                    }
                }

            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .padding(.top, FinFlowSpacing.lg)
            .padding(.bottom, FinFlowSpacing.xl)
        }
        .background(FinFlowColor.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.background)
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(LocalizedStringKey(title))
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
            Text(value)
                .font(FinFlowFont.amountLarge)
                .monospacedDigit()
                .foregroundStyle(FinFlowColor.ink)
        }
    }

    private func providerRow(_ provider: FinancialProviderDescriptor) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            HStack(alignment: .firstTextBaseline, spacing: FinFlowLayout.groupSpacing) {
                Image(systemName: symbol(for: provider))
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .frame(width: 22)
                Text(LocalizedStringKey(provider.id == ManualAccountProvider.identifier ? "手动账户" : provider.name))
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
                Spacer(minLength: FinFlowLayout.tightSpacing)
                Text(LocalizedStringKey(provider.isAvailableInThisBuild ? "已启用" : "未配置"))
                    .font(.system(.caption2, design: .default, weight: .semibold))
                    .foregroundStyle(provider.isAvailableInThisBuild ? FinFlowColor.brandInk : FinFlowColor.textTertiary)
            }
        }
        .padding(.vertical, FinFlowLayout.groupSpacing)
    }

    private func symbol(for provider: FinancialProviderDescriptor) -> String {
        switch provider.id {
        case ManualAccountProvider.identifier: "hand.tap"
        case "apple.financekit": "apple.logo"
        case "plaid": "building.columns"
        case "regional.openbanking": "globe"
        case "statement.import": "doc.text"
        default: "link"
        }
    }
}
