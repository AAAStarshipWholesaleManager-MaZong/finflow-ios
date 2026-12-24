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
                    subtitle: "FinFlow 把连接能力放在独立服务层。当前构建仅启用手动账户，不会显示虚假的实时连接。",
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

                Text("补充核对：Plaid 官方文档显示美国/加拿大覆盖超过 10,000 家机构，欧洲另有覆盖；Plaid 按量计费并需要服务端密钥。Apple FinanceKit 目前仅支持美国 Apple Card / Apple Cash / Savings 与英国部分 Open Banking 机构，而且需要单独的 Apple entitlement 与 App Store Finance 资质。区域 Open Banking 与账单导入都需要单独的合规、合同或解析器。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("因此，支付宝、微信支付以及其他银行账户的个人余额自动同步必须在取得官方接口授权或可用合作渠道后才能接入。当前所有连接状态都保持真实：手动账户 = 手动账户，未配置 = 未配置。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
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
            Text(title)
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
                VStack(alignment: .leading, spacing: 2) {
                    Text(provider.id == ManualAccountProvider.identifier ? "手动账户" : provider.name)
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                    Text(provider.summary)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: FinFlowLayout.tightSpacing)
                Text(provider.isAvailableInThisBuild ? "已启用" : "未配置")
                    .font(.system(.caption2, design: .default, weight: .semibold))
                    .foregroundStyle(provider.isAvailableInThisBuild ? FinFlowColor.brandInk : FinFlowColor.textTertiary)
            }

            Text("覆盖：\(provider.coverage)")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("账户类型：\(provider.accountTypes)")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("接入要求：\(provider.requirements)")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text(provider.availabilityNote)
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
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
