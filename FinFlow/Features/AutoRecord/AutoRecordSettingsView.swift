import SwiftData
import SwiftUI

/// Auto-record settings: paste a payment / bank message to record it, toggle
/// the feature and choose which accounts take part. WeChat Pay and Alipay get
/// default accounts so their messages always have a target.
struct AutoRecordSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    @AppStorage(FinFlowAutoRecordService.enabledKey) private var autoRecordEnabled = true
    @State private var messageText = ""
    @State private var resultMessage: String?
    @State private var errorMessage: String?
    @State private var isRecorded = false

    private var eligibleAccounts: [Account] {
        accounts.filter { $0.type.isBankCardStyle || $0.type == .wechat || $0.type == .alipay }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Toggle(isOn: $autoRecordEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("消费自动记录")
                                .font(FinFlowFont.strong)
                                .foregroundStyle(FinFlowColor.ink)
                            Text("快捷指令与粘贴信息会直接记入匹配的账户")
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textSecondary)
                        }
                    }
                    .tint(FinFlowColor.brandInk)
                    .padding(16)
                    .ffInputCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("识别并记录")
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.ink)

                        TextEditor(text: $messageText)
                            .font(FinFlowFont.body)
                            .foregroundStyle(FinFlowColor.ink)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 110)
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: FinFlowRadius.input, style: .continuous)
                                    .fill(FinFlowColor.surfaceMuted)
                            )
                            .overlay(alignment: .topLeading) {
                                if messageText.isEmpty {
                                    Text("粘贴微信、支付宝或银行消费信息")
                                        .font(FinFlowFont.body)
                                        .foregroundStyle(FinFlowColor.textTertiary)
                                        .padding(.horizontal, 15)
                                        .padding(.vertical, 18)
                                        .allowsHitTesting(false)
                                }
                            }
                            .accessibilityIdentifier("autoRecord.text")

                        Button {
                            record()
                        } label: {
                            Text("识别并记录")
                                .font(FinFlowFont.strong)
                                .foregroundStyle(FinFlowColor.onBrand)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(
                                    RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                                        .fill(FinFlowColor.brand)
                                )
                        }
                        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                        .disabled(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("autoRecord.import")

                        if let errorMessage {
                            Text(LocalizedStringKey(errorMessage))
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.expense)
                                .accessibilityIdentifier("autoRecord.error")
                        }

                        if let resultMessage {
                            HStack(spacing: 8) {
                                Image(systemName: isRecorded ? "checkmark.circle.fill" : "info.circle.fill")
                                    .foregroundStyle(isRecorded ? FinFlowColor.brandInk : FinFlowColor.textSecondary)
                                Text(resultMessage)
                                    .font(FinFlowFont.caption)
                                    .foregroundStyle(FinFlowColor.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityIdentifier("autoRecord.result")
                        }
                    }
                    .padding(16)
                    .ffInputCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("自动记录账户")
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.ink)

                        if eligibleAccounts.isEmpty {
                            Text("还没有微信、支付宝或银行卡账户。导入信息时会自动创建默认钱包。")
                                .font(FinFlowFont.caption)
                                .foregroundStyle(FinFlowColor.textSecondary)
                        } else {
                            ForEach(eligibleAccounts) { account in
                                HStack(spacing: 12) {
                                    Image(systemName: account.icon)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(FinFlowColor.brandInk)
                                        .frame(width: 32, height: 32)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(FinFlowColor.surfaceMuted)
                                        )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(account.name)
                                            .font(FinFlowFont.label)
                                            .foregroundStyle(FinFlowColor.ink)
                                        if let tail = account.lastFourDigits, !tail.isEmpty {
                                            Text("尾号 \(tail)")
                                                .font(FinFlowFont.caption)
                                                .foregroundStyle(FinFlowColor.textSecondary)
                                        } else {
                                            Text(account.type.cardFaceTitle)
                                                .font(FinFlowFont.caption)
                                                .foregroundStyle(FinFlowColor.textSecondary)
                                        }
                                    }
                                    Spacer(minLength: 8)
                                    Toggle(
                                        "",
                                        isOn: Binding(
                                            get: { account.autoRecordEnabled ?? true },
                                            set: { newValue in
                                                account.autoRecordEnabled = newValue
                                                try? modelContext.save()
                                                FinFlowHaptics.selection()
                                            }
                                        )
                                    )
                                    .labelsHidden()
                                    .tint(FinFlowColor.brandInk)
                                    .accessibilityLabel(account.name)
                                }
                                .padding(.vertical, 4)
                                if account.id != eligibleAccounts.last?.id {
                                    Rectangle()
                                        .fill(FinFlowColor.hairline)
                                        .frame(height: 0.5)
                                }
                            }
                        }

                        Button {
                            FinFlowAutoRecordService.ensureDefaultWallets(in: modelContext)
                            FinFlowHaptics.selection()
                        } label: {
                            Text("准备微信与支付宝默认账户")
                                .font(FinFlowFont.label)
                                .foregroundStyle(FinFlowColor.brandInk)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("autoRecord.prepareWallets")
                    }
                    .padding(16)
                    .ffInputCard()

                    Text("在「快捷指令」中搜索 FinFlow 并添加「导入消费信息」或「记录一笔消费」，即可把支付信息和银行短信直接记账。")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.groupSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("消费自动记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("autoRecord.done")
                }
            }
            .onAppear {
                FinFlowAutoRecordService.ensureDefaultWallets(in: modelContext)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private func record() {
        errorMessage = nil
        resultMessage = nil
        isRecorded = false
        let text = messageText
        do {
            let result = try FinFlowAutoRecordService.record(text: text, in: modelContext)
            isRecorded = !result.duplicated
            resultMessage = result.duplicated
                ? "这笔消费已经记录过了"
                : "\(result.summary) → \(result.accountName)"
            if !result.duplicated {
                messageText = ""
                FinFlowHaptics.success()
            }
        } catch let error as PaymentParseError {
            errorMessage = error.message
        } catch let error as AutoRecordError {
            errorMessage = error.message
        } catch {
            errorMessage = "记录失败，请稍后重试"
        }
    }
}
