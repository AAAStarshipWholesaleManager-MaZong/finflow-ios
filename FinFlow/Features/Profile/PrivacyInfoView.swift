import SwiftUI

struct PrivacyInfoView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FinFlowLayout.moduleSpacing) {
                FinFlowSheetHeader(
                    title: "隐私",
                    subtitle: "FinFlow 当前是一个本机账本，数据边界是清楚的。",
                    closeAccessibilityLabel: "关闭隐私说明",
                    onClose: { dismiss() }
                )

                privacySection(
                    title: "数据存储",
                    text: "账单、账户、分类、预算和储蓄目标保存在这台设备的本地 SwiftData 存储中。当前版本没有云端数据库、银行或支付平台连接。"
                )

                privacySection(
                    title: "金融账户连接",
                    text: "FinanceKit、Plaid 和区域 Open Banking 目前都没有在本构建中接入。账户会明确显示为手动账户；页面不会伪造已连接状态、同步时间或银行余额。"
                )

                privacySection(
                    title: "敏感凭据",
                    text: "FinFlow 不采集、不保存完整卡号、CVV、有效期、网银密码、支付密码或短信验证码。账户卡片只展示用户填写的最多 4 位脱敏尾号。"
                )

                privacySection(
                    title: "导出与删除",
                    text: "当前版本尚未启用云端账户，因此没有云端“删除账户”操作。删除本机数据需要单独的数据清理流程，当前窗口不会静默清空你的账本。"
                )

                privacySection(
                    title: "第三方品牌",
                    text: "支付宝、微信支付、PayPal、银行与卡组织的名称和标志用于识别用户自己的账户。标志来自公开矢量资料（阿里巴巴 Iconfont、Wikimedia、theSVG、Worldvectorlogo、VectorLogoZone 等），不含手绘图标；商标归各自权利人所有。"
                )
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

    private func privacySection(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            Text(LocalizedStringKey(title))
                .font(FinFlowFont.strong)
                .foregroundStyle(FinFlowColor.ink)
            Text(text)
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
