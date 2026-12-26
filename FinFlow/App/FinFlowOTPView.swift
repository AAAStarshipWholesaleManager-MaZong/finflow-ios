import SwiftUI

enum FinFlowOTPTone {
    case dark
    case adaptive
}

/// Six separated code boxes backed by one hidden text field. It supports
/// system one-time-code autofill, automatic verification at six digits,
/// server-driven cooldown/expiry feedback and resending. The client never
/// invents a code; every request and verification goes through FinFlowSession.
struct FinFlowOTPVerificationView: View {
    let email: String
    let mode: FinFlowAuthEmailMode
    let nickname: String?
    let tone: FinFlowOTPTone
    let requestOnAppear: Bool
    let onVerified: (FinFlowEmailVerifyOutcome) -> Void
    let onChangeEmail: (() -> Void)?

    @Environment(FinFlowSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var code = ""
    @State private var errorKey: String?
    @State private var isVerifying = false
    @State private var isSending = false
    @State private var resendAvailableAt: Date
    @State private var didAutoRequest = false
    @FocusState private var focused: Bool

    init(
        email: String,
        mode: FinFlowAuthEmailMode,
        nickname: String? = nil,
        tone: FinFlowOTPTone = .adaptive,
        resendAvailableAt: Date = Date().addingTimeInterval(TimeInterval(FinFlowSessionPolicy.resendCooldown)),
        requestOnAppear: Bool = false,
        initialCode: String = "",
        onVerified: @escaping (FinFlowEmailVerifyOutcome) -> Void,
        onChangeEmail: (() -> Void)? = nil
    ) {
        self.email = email
        self.mode = mode
        self.nickname = nickname
        self.tone = tone
        self.requestOnAppear = requestOnAppear
        self.onVerified = onVerified
        self.onChangeEmail = onChangeEmail
        _resendAvailableAt = State(initialValue: resendAvailableAt)
        _code = State(initialValue: String(initialCode.filter(\.isNumber).prefix(6)))
    }

    var body: some View {
        ZStack {
            VStack(spacing: 22) {
                VStack(spacing: 8) {
                    Text("输入验证码")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(primaryText)
                        .accessibilityAddTraits(.isHeader)
                    Text(L10n.format("验证码已发送至 %@", email))
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(secondaryText)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .truncationMode(.middle)
                }

                codeField

                if let errorKey {
                    Text(LocalizedStringKey(errorKey))
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.expense)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("auth.otpError")
                }

                resendControl

                if let onChangeEmail {
                    Button {
                        FinFlowHaptics.selection()
                        focused = false
                        onChangeEmail()
                    } label: {
                        Text("修改邮箱")
                            .font(FinFlowFont.label)
                            .foregroundStyle(accent)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.97, pressedOpacity: 0.75))
                    .disabled(isVerifying || isSending)
                    .accessibilityIdentifier("auth.changeEmail")
                }
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 440)

            if isVerifying {
                EmailVerificationLoadingView()
            }
        }
        .onChange(of: code) { _, newValue in
            let digits = newValue.filter(\.isNumber)
            if digits != newValue {
                code = String(digits.prefix(6))
                return
            }
            if newValue.count > 6 {
                code = String(newValue.prefix(6))
                return
            }
            errorKey = nil
            if code.count == 6, !isVerifying, !isSending {
                verify()
            }
        }
        .task {
            if code.count == 6 {
                verify()
                return
            }
            if requestOnAppear, !didAutoRequest {
                didAutoRequest = true
                sendCode()
            }
            try? await Task.sleep(nanoseconds: 350_000_000)
            focused = true
        }
    }

    // MARK: Code field

    private var codeField: some View {
        ZStack {
            HStack(spacing: 8) {
                ForEach(0..<6, id: \.self) { index in
                    let digit = digit(at: index)
                    Text(digit)
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(primaryText)
                        .contentTransition(.numericText())
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(
                            boxFill,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(
                                    borderColor(for: index),
                                    lineWidth: focused && index == min(code.count, 5) ? 1.4 : 0.8
                                )
                        }
                        .shadow(
                            color: focused && index == min(code.count, 5)
                                ? accent.opacity(0.22)
                                : .clear,
                            radius: 12
                        )
                }
            }
            .accessibilityHidden(true)
            .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: code)

            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused($focused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .frame(maxWidth: .infinity, minHeight: 58)
                .opacity(0.02)
                .accessibilityLabel(L10n.string("验证码"))
                .accessibilityIdentifier("auth.code")
                .disabled(isVerifying || isSending)
        }
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
    }

    private func digit(at index: Int) -> String {
        guard index < code.count else { return "" }
        let start = code.index(code.startIndex, offsetBy: index)
        return String(code[start])
    }

    private var resendControl: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = max(0, Int(ceil(resendAvailableAt.timeIntervalSince(context.date))))
            Button {
                FinFlowHaptics.selection()
                sendCode()
            } label: {
                Group {
                    if isSending {
                        EmailSendingView(tint: tone == .dark ? .white : FinFlowColor.brandInk)
                    } else if remaining > 0 {
                        Text(L10n.format("重新发送（%lld 秒）", remaining))
                    } else {
                        Text("重新发送验证码")
                    }
                }
                .font(FinFlowFont.label)
                .foregroundStyle(accent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97, pressedOpacity: 0.75))
            .disabled(remaining > 0 || isSending || isVerifying)
            .opacity(remaining > 0 ? 0.65 : 1)
            .accessibilityIdentifier("auth.resend")
        }
    }

    // MARK: Actions

    private func sendCode() {
        guard !isSending, !isVerifying else { return }
        isSending = true
        errorKey = nil
        Task {
            do {
                let response = try await session.requestEmailCode(
                    email: email,
                    mode: mode,
                    nickname: nickname
                )
                isSending = false
                code = ""
                resendAvailableAt = Date().addingTimeInterval(
                    TimeInterval(response.resendAfter ?? FinFlowSessionPolicy.resendCooldown)
                )
                errorKey = nil
                focused = true
            } catch let error as FinFlowAuthError {
                isSending = false
                errorKey = error.messageKey
                if let retryAfter = error.retryAfter {
                    resendAvailableAt = Date().addingTimeInterval(TimeInterval(retryAfter))
                }
            } catch {
                isSending = false
                errorKey = "操作失败，请稍后重试"
            }
        }
    }

    private func verify() {
        guard !isVerifying, !isSending else { return }
        isVerifying = true
        errorKey = nil
        focused = false
        Task {
            do {
                let outcome = try await session.verifyEmailCode(email: email, code: code, mode: mode)
                isVerifying = false
                onVerified(outcome)
            } catch let error as FinFlowAuthError {
                isVerifying = false
                errorKey = error.messageKey
                if error.code == "code_expired"
                    || error.code == "challenge_not_found"
                    || error.code == "too_many_attempts" {
                    code = ""
                }
                focused = true
            } catch {
                isVerifying = false
                errorKey = "操作失败，请稍后重试"
                focused = true
            }
        }
    }

    // MARK: Tone

    private var primaryText: Color {
        tone == .dark ? .white : FinFlowColor.ink
    }

    private var secondaryText: Color {
        tone == .dark ? Color.white.opacity(0.64) : FinFlowColor.textSecondary
    }

    private var accent: Color {
        tone == .dark ? Color(hex: 0x8FC2FF) : FinFlowColor.brandInk
    }

    private var boxFill: Color {
        tone == .dark ? Color.white.opacity(0.06) : FinFlowColor.surfaceMuted
    }

    private func borderColor(for index: Int) -> Color {
        let isCurrent = focused && index == min(code.count, 5)
        if isCurrent {
            return accent.opacity(0.9)
        }
        if index < code.count {
            return tone == .dark ? Color.white.opacity(0.30) : FinFlowColor.brandInk.opacity(0.45)
        }
        return tone == .dark ? Color.white.opacity(0.13) : FinFlowColor.hairline
    }
}
