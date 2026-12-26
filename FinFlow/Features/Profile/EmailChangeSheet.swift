import SwiftUI

/// Changing the sign-in email always requires a code delivered to the new
/// address and verified by the account service. The client cannot bypass it.
struct EmailChangeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(FinFlowSession.self) private var session

    @State private var newEmail = ""
    @State private var sent = false
    @State private var emailChangeRequested = false
    @State private var isSending = false
    @State private var errorKey: String?
    @State private var resendAvailableAt = Date().addingTimeInterval(TimeInterval(FinFlowSessionPolicy.resendCooldown))

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowColor.groupedBackground.ignoresSafeArea()

                if session.usesSupabaseAuth {
                    if emailChangeRequested {
                        confirmationView
                    } else {
                        entryForm
                    }
                } else if sent {
                    FinFlowOTPVerificationView(
                        email: normalizedEmail,
                        mode: .changeEmail,
                        tone: .adaptive,
                        resendAvailableAt: resendAvailableAt,
                        onVerified: { outcome in
                            if case .emailChanged = outcome {
                                dismiss()
                            }
                        },
                        onChangeEmail: {
                            errorKey = nil
                            sent = false
                        }
                    )
                    .padding(.top, 28)
                } else {
                    entryForm
                }
            }
            .navigationTitle("更改邮箱")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .accessibilityIdentifier("emailChange.cancel")
                }
            }
        }
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private var entryForm: some View {
        Form {
            Section {
                TextField("新邮箱地址", text: $newEmail)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("emailChange.newEmail")
            } header: {
                Text("新邮箱")
            }

            if let errorKey {
                Section {
                    Text(LocalizedStringKey(errorKey))
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.expense)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("emailChange.error")
                }
            }

            Section {
                Button {
                    sendCode()
                } label: {
                    HStack(spacing: 8) {
                        if isSending {
                            ProgressView()
                                .controlSize(.small)
                                .tint(FinFlowColor.onBrand)
                        }
                        Text(LocalizedStringKey(session.usesSupabaseAuth ? "发送确认邮件" : "发送验证码"))
                            .font(FinFlowFont.strong)
                    }
                    .foregroundStyle(FinFlowColor.onBrand)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(
                        FinFlowColor.brand,
                        in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                    )
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                .disabled(isSending || normalizedEmail.isEmpty)
                .opacity(normalizedEmail.isEmpty ? 0.5 : 1)
                .accessibilityIdentifier("emailChange.send")
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
        }
        .scrollContentBackground(.hidden)
        .background(FinFlowColor.groupedBackground)
        .scrollDismissesKeyboard(.interactively)
    }

    private var normalizedEmail: String {
        newEmail.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func isValidEmail(_ value: String) -> Bool {
        let parts = value.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let domain = parts[1]
        return domain.contains(".") && !domain.hasPrefix(".") && !domain.hasSuffix(".")
    }

    private func sendCode() {
        guard !isSending else { return }
        errorKey = nil
        guard isValidEmail(normalizedEmail) else {
            errorKey = "请输入有效的邮箱地址"
            return
        }
        isSending = true
        Task {
            if session.usesSupabaseAuth {
                do {
                    try await session.requestEmailChange(newEmail: normalizedEmail)
                    isSending = false
                    emailChangeRequested = true
                } catch let error as FinFlowAuthError {
                    isSending = false
                    errorKey = error.messageKey
                } catch {
                    isSending = false
                    errorKey = "操作失败，请稍后重试"
                }
                return
            }
            do {
                let response = try await session.requestEmailCode(
                    email: normalizedEmail,
                    mode: .changeEmail
                )
                isSending = false
                resendAvailableAt = Date().addingTimeInterval(
                    TimeInterval(response.resendAfter ?? FinFlowSessionPolicy.resendCooldown)
                )
                sent = true
            } catch let error as FinFlowAuthError {
                isSending = false
                errorKey = error.messageKey
            } catch {
                isSending = false
                errorKey = "操作失败，请稍后重试"
            }
        }
    }

    private var confirmationView: some View {
        VStack(spacing: 16) {
            Image(systemName: "envelope.badge")
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(FinFlowColor.brandInk)
                .accessibilityHidden(true)
            Text("确认邮件已发送")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(FinFlowColor.ink)
                .accessibilityAddTraits(.isHeader)
            Text(L10n.format("请打开发送至 %@ 的邮件并完成确认，确认后请重新登录。", normalizedEmail))
                .font(FinFlowFont.body)
                .foregroundStyle(FinFlowColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                FinFlowHaptics.selection()
                dismiss()
            } label: {
                Text("完成")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.onBrand)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        FinFlowColor.brand,
                        in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                    )
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97))
            .accessibilityIdentifier("emailChange.done")
        }
        .padding(.horizontal, 28)
        .padding(.top, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
