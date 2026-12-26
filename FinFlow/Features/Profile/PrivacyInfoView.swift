import SwiftUI

enum FinFlowLegalDocumentKind: String, Identifiable {
    case privacyPolicy = "privacy"
    case termsOfUse = "terms"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .privacyPolicy: "隐私政策"
        case .termsOfUse: "用户协议"
        }
    }

    var sections: [(title: String, body: String)] {
        switch self {
        case .privacyPolicy:
            return [
                (
                    "账本数据",
                    "账户、交易、转账、分类、预算和储蓄目标保存在这台设备的本地 SwiftData 数据库中。FinFlow 当前不上传账本，也不连接银行、支付平台或开放银行服务。"
                ),
                (
                    "账户与邮箱",
                    "使用邮箱登录时，FinFlow 会把你的邮箱、昵称、可选的个人资料（生日、国家或地区、城市、时区、简介）以及登录会话发送到所配置的 FinFlow 账号服务，用于发送验证码、维持登录和管理账户。你可以在应用内修改或清除选填资料。"
                ),
                (
                    "邮件与验证码",
                    "验证码由账号服务生成、保存哈希并在服务端校验，客户端不会生成或保存验证码。邮件通过第三方邮件服务发送，邮件服务商会获得你的邮箱地址和邮件内容。"
                ),
                (
                    "头像与照片",
                    "头像通过系统照片选择器选取，只在你确认裁剪后保存到本设备。FinFlow 不会申请完整相册权限，也不会上传原始照片或头像。"
                ),
                (
                    "Face ID 与设备密码",
                    "本地验证使用 Apple LocalAuthentication 调用 Face ID、Touch ID 或设备密码。FinFlow 不读取、不保存、不上传人脸或其他生物特征数据，只在本机保存是否已开启保护。Face ID 只用于解锁私密界面，不替代邮箱账户认证。"
                ),
                (
                    "位置信息",
                    "国家或地区、城市由你手动选择或填写。FinFlow 不会为了个人资料申请或读取精确地理位置。"
                ),
                (
                    "登录状态",
                    "登录会话、会话令牌和最近认证时间保存在系统 Keychain 中。连续 7 天没有经过有效认证活动后，需要重新验证邮箱。服务端可以撤销会话，撤销后本机会话立即失效。"
                ),
                (
                    "删除与保留",
                    "你可以在“隐私与账户安全”中发起账户删除。删除账号会移除账号服务中的账户与个人资料并结束登录会话；本机账本数据仍由你在此设备上保管。退出登录只会清除此设备的登录会话。"
                ),
                (
                    "数据最小化",
                    "FinFlow 不收集广告标识符，不接入分析或跟踪 SDK。生日、国家或地区、城市、时区、头像和简介均为选填，并可随时清除。"
                )
            ]
        case .termsOfUse:
            return [
                (
                    "服务说明",
                    "FinFlow 是用于记录个人财务的本地记账工具，不提供银行、支付、投资、税务或法律建议，也不代为保管资金。"
                ),
                (
                    "账户与登录",
                    "邮箱账户通过邮箱验证码登录。请妥善保管你的邮箱与验证码，不要将验证码提供给他人。你也可以使用此设备上的本机账户访问本地账本。"
                ),
                (
                    "你填写的内容",
                    "你需要对账本记录和个人资料的准确性负责。本机账本可能因设备损坏、卸载应用或系统清除而丢失，建议定期使用应用内导出功能备份。"
                ),
                (
                    "可接受使用",
                    "不得利用 FinFlow 从事违法活动、未经授权访问他人账户，或以自动化方式滥用账号服务、验证码和邮件发送能力。"
                ),
                (
                    "服务可用性",
                    "邮箱登录依赖账号服务和邮件服务，可能因网络或服务维护而中断。在服务不可用时，你仍可以使用此设备上已建立的本机会话或本机账户。"
                ),
                (
                    "账户删除与终止",
                    "你可以在应用内发起账户删除。删除邮箱账户后，账号服务中的账户资料和登录会话会被移除；再次使用需要重新创建账户。"
                ),
                (
                    "免责声明",
                    "FinFlow 按现状提供。在法律允许的范围内，我们不对因使用或无法使用本应用造成的间接损失承担责任。"
                ),
                (
                    "变更",
                    "本协议或隐私政策发生变更时，我们会在应用内发布更新后的文本。继续使用即表示你接受更新后的条款。"
                )
            ]
        }
    }
}

struct FinFlowLegalDocumentView: View {
    @Environment(\.dismiss) private var dismiss
    let kind: FinFlowLegalDocumentKind

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("最近更新：2026 年 12 月")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textTertiary)

                    ForEach(Array(kind.sections.enumerated()), id: \.offset) { _, section in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(LocalizedStringKey(section.title))
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(FinFlowColor.ink)
                            Text(LocalizedStringKey(section.body))
                                .font(.system(size: 15, weight: .regular))
                                .foregroundStyle(FinFlowColor.textSecondary)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(FinFlowColor.background.ignoresSafeArea())
            .navigationTitle(LocalizedStringKey(kind.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationBackground(FinFlowColor.background)
    }
}

/// Source-compatible wrapper for any older call site.
struct PrivacyInfoView: View {
    var body: some View {
        FinFlowLegalDocumentView(kind: .privacyPolicy)
    }
}
