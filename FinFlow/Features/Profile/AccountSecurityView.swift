import SwiftData
import SwiftUI

private enum SecuritySheet: String, Identifiable {
    case privacy
    case export
    case deleteOTP

    var id: String { rawValue }
}

/// Privacy and account safety: current login, active devices, policy, data
/// export and in-app account deletion. Sign out stays at the bottom of Profile.
struct AccountSecurityView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(FinFlowSession.self) private var session
    @Environment(FinFlowBiometricAuth.self) private var biometric
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    @State private var activeSheet: SecuritySheet?
    @State private var showDeleteConfirmation = false
    @State private var showDeleteError = false
    @State private var deleteErrorKey = "账号服务尚未配置"
    @State private var isDeleting = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Text("当前邮箱")
                            .foregroundStyle(FinFlowColor.ink)
                        Spacer(minLength: 8)
                        Text(session.signedInEmail ?? session.email ?? L10n.string("未设置"))
                            .foregroundStyle(FinFlowColor.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    NavigationLink {
                        LoginDevicesView()
                    } label: {
                        Text("登录设备")
                            .foregroundStyle(FinFlowColor.ink)
                    }
                    .accessibilityIdentifier("security.devices")
                } header: {
                    Text("登录与安全")
                }

                Section {
                    Button {
                        activeSheet = .privacy
                    } label: {
                        linkRow(title: "隐私政策")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("security.privacy")

                    Button {
                        activeSheet = .export
                    } label: {
                        linkRow(title: "数据导出")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("security.export")

                    Button(role: .destructive) {
                        FinFlowHaptics.selection()
                        showDeleteConfirmation = true
                    } label: {
                        Text("删除账户")
                            .foregroundStyle(FinFlowColor.expense)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("security.deleteAccount")
                } header: {
                    Text("隐私与数据")
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("隐私与账户安全")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .privacy:
                    FinFlowLegalDocumentView(kind: .privacyPolicy)
                case .export:
                    ExportDataView()
                case .deleteOTP:
                    AccountDeletionOTPView(email: session.signedInEmail ?? session.email ?? "") {
                        clearPersonalProfile()
                        biometric.disable()
                        activeSheet = nil
                        dismiss()
                    }
                }
            }
            .confirmationDialog(
                session.isEmailAccount ? "删除邮箱账户" : "删除本机账户",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("删除账户", role: .destructive) {
                    beginDeletion()
                }
                Button("取消", role: .cancel) {}
            } message: {
                if session.isEmailAccount {
                    Text("将删除账号服务中的账户与个人资料，并清除此设备上的个人资料。本机账本记录仍保留。")
                } else {
                    Text("将删除此设备上的本机账户与个人资料。本机账本记录仍保留。")
                }
            }
            .alert("无法删除账户", isPresented: $showDeleteError) {
                Button("好", role: .cancel) {}
            } message: {
                Text(LocalizedStringKey(deleteErrorKey))
            }
            .overlay {
                if isDeleting {
                    ZStack {
                        Color.black.opacity(0.32)
                            .ignoresSafeArea()
                        ProgressView()
                            .controlSize(.large)
                            .tint(.white)
                    }
                }
            }
        }
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private func linkRow(title: String) -> some View {
        HStack {
            Text(LocalizedStringKey(title))
                .foregroundStyle(FinFlowColor.ink)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(FinFlowColor.textTertiary)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func beginDeletion() {
        if session.isEmailAccount {
            guard session.isAuthServiceConfigured else {
                deleteErrorKey = "账号服务尚未配置"
                showDeleteError = true
                return
            }
            guard let email = session.signedInEmail, !email.isEmpty else {
                deleteErrorKey = "未设置邮箱地址"
                showDeleteError = true
                return
            }
            if session.usesSupabaseAuth {
                Task {
                    isDeleting = true
                    do {
                        try await session.deleteEmailAccount()
                        isDeleting = false
                        clearPersonalProfile()
                        biometric.disable()
                        dismiss()
                    } catch let error as FinFlowAuthError {
                        isDeleting = false
                        deleteErrorKey = error.messageKey
                        showDeleteError = true
                    } catch {
                        isDeleting = false
                        deleteErrorKey = "操作失败，请稍后重试"
                        showDeleteError = true
                    }
                }
            } else {
                activeSheet = .deleteOTP
            }
        } else {
            session.deleteLocalAccount()
            clearPersonalProfile()
            biometric.disable()
            dismiss()
        }
    }

    private func clearPersonalProfile() {
        guard let profile = profiles.first else { return }
        FinFlowAvatarStore.delete(named: profile.avatarFileName)
        profile.displayName = L10n.string("朋友")
        profile.bio = nil
        profile.birthday = nil
        profile.countryCode = nil
        profile.city = nil
        profile.timezoneIdentifier = nil
        profile.avatarFileName = nil
        try? modelContext.save()
    }
}

/// Sends a server-generated deletion code to the account email. The code is
/// verified by the account service before the account and sessions are removed.
private struct AccountDeletionOTPView: View {
    @Environment(\.dismiss) private var dismiss
    let email: String
    let onDeleted: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowColor.groupedBackground.ignoresSafeArea()
                FinFlowOTPVerificationView(
                    email: email,
                    mode: .deleteAccount,
                    tone: .adaptive,
                    requestOnAppear: true,
                    onVerified: { outcome in
                        if case .deleted = outcome {
                            onDeleted()
                        }
                    },
                    onChangeEmail: nil
                )
                .padding(.top, 28)
            }
            .navigationTitle("删除账户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .presentationBackground(FinFlowColor.groupedBackground)
    }
}

// MARK: - Login devices

struct LoginDevicesView: View {
    @Environment(FinFlowSession.self) private var session

    @State private var sessions: [FinFlowAuthSessionInfo] = []
    @State private var isLoading = true
    @State private var errorKey: String?
    @State private var revokingID: String?
    @State private var isRevokingOthers = false

    var body: some View {
        List {
            if session.usesSupabaseAuth {
                Section {
                    deviceRow(
                        title: L10n.string("当前设备"),
                        detail: session.signedInEmail ?? "",
                        isCurrent: true
                    )
                }
                Section {
                    Button(role: .destructive) {
                        FinFlowHaptics.selection()
                        revokeOthers()
                    } label: {
                        HStack(spacing: 8) {
                            if isRevokingOthers {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            Text("退出其他设备")
                                .foregroundStyle(FinFlowColor.expense)
                        }
                    }
                    .disabled(isRevokingOthers)
                    .accessibilityIdentifier("devices.revokeOthers")
                }
                if let errorKey {
                    Section {
                        Text(LocalizedStringKey(errorKey))
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }
                }
            } else if !session.isEmailAccount {
                Section {
                    deviceRow(
                        title: L10n.string("此设备"),
                        detail: L10n.string("本机账户"),
                        isCurrent: true
                    )
                } footer: {
                    Text("本机账户的登录会话只保存在此设备，连续 7 天没有活动后需要重新验证。")
                }
            } else if isLoading {
                Section {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("正在加载")
                            .foregroundStyle(FinFlowColor.textSecondary)
                    }
                }
            } else if let errorKey {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(LocalizedStringKey(errorKey))
                            .font(FinFlowFont.body)
                            .foregroundStyle(FinFlowColor.textSecondary)
                        Button("重试") {
                            Task { await load() }
                        }
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.brandInk)
                    }
                    .padding(.vertical, 4)
                }
            } else if sessions.isEmpty {
                Section {
                    Text("没有已登录的设备")
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
            } else {
                Section {
                    ForEach(sessions) { info in
                        deviceRow(
                            title: info.current == true
                                ? L10n.string("当前设备")
                                : (info.deviceName?.isEmpty == false ? info.deviceName! : L10n.string("FinFlow 设备")),
                            detail: activityLabel(info),
                            isCurrent: info.current == true,
                            canRevoke: info.current != true,
                            revoke: {
                                revoke(info)
                            }
                        )
                    }
                } footer: {
                    Text("退出其他设备会立即撤销该设备上的登录会话。")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(FinFlowColor.groupedBackground.ignoresSafeArea())
        .navigationTitle("登录设备")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if !session.usesSupabaseAuth {
                await load()
            }
        }
    }

    private func revokeOthers() {
        guard !isRevokingOthers else { return }
        errorKey = nil
        isRevokingOthers = true
        Task {
            do {
                try await session.revokeOtherDevices()
                isRevokingOthers = false
            } catch let error as FinFlowAuthError {
                isRevokingOthers = false
                errorKey = error.messageKey
            } catch {
                isRevokingOthers = false
                errorKey = "操作失败，请稍后重试"
            }
        }
    }

    private func deviceRow(
        title: String,
        detail: String,
        isCurrent: Bool,
        canRevoke: Bool = false,
        revoke: @escaping () -> Void = {}
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(title)
                        .foregroundStyle(FinFlowColor.ink)
                    if isCurrent {
                        Text("当前")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(FinFlowColor.brandInk)
                    }
                }
                if !detail.isEmpty {
                    Text(detail)
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            if canRevoke {
                Button("退出", role: .destructive) {
                    FinFlowHaptics.selection()
                    revoke()
                }
                .font(FinFlowFont.label)
                .disabled(revokingID != nil)
                .accessibilityIdentifier("device.revoke")
            }
        }
        .padding(.vertical, 4)
    }

    private func load() async {
        isLoading = true
        errorKey = nil
        do {
            let loaded = try await session.fetchSessions()
            sessions = loaded
            if let current = loaded.first(where: { $0.current == true }) {
                session.rememberCurrentSession(id: current.id)
            }
            isLoading = false
        } catch let error as FinFlowAuthError {
            isLoading = false
            errorKey = error.messageKey
        } catch {
            isLoading = false
            errorKey = "操作失败，请稍后重试"
        }
    }

    private func revoke(_ info: FinFlowAuthSessionInfo) {
        guard revokingID == nil else { return }
        revokingID = info.id
        Task {
            do {
                try await session.revokeSession(id: info.id)
                await load()
            } catch let error as FinFlowAuthError {
                errorKey = error.messageKey
                isLoading = false
            } catch {
                errorKey = "操作失败，请稍后重试"
                isLoading = false
            }
            revokingID = nil
        }
    }

    private func activityLabel(_ info: FinFlowAuthSessionInfo) -> String {
        let raw = info.lastSeenAt ?? info.lastAuthenticatedActivityAt
        guard let date = FinFlowISO8601.date(from: raw) else { return "" }
        return L10n.format(
            "最近活动：%@",
            date.formatted(.dateTime.year().month().day().hour().minute().locale(FinFlowLanguage.activeLocale))
        )
    }
}
