import PhotosUI
import SwiftData
import SwiftUI
import UIKit

private enum EditProfileSheet: Identifiable {
    case birthday
    case country
    case timezone
    case email
    case crop(FinFlowCropSource)

    var id: String {
        switch self {
        case .birthday: "birthday"
        case .country: "country"
        case .timezone: "timezone"
        case .email: "email"
        case .crop(let source): "crop-\(source.id)"
        }
    }
}

/// The full profile editor. Nickname is the only required field; avatar,
/// birthday, country/region, city, time zone and bio can all be cleared.
/// Avatar picking uses PhotosPicker (no full-library permission), and location
/// is entered manually without ever asking for GPS.
struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(FinFlowSession.self) private var session
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    @State private var didLoad = false
    @State private var nickname = ""
    @State private var bio = ""
    @State private var birthday: Date?
    @State private var countryCode: String?
    @State private var city = ""
    @State private var timezoneIdentifier: String?
    @State private var avatarFileName: String?
    @State private var pendingAvatar: UIImage?
    @State private var removeAvatar = false

    @State private var photoItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var activeSheet: EditProfileSheet?
    @State private var isSaving = false
    @State private var errorKey: String?
    @State private var showClearConfirm = false

    private var currentEmail: String {
        session.signedInEmail ?? session.email ?? ""
    }

    private var displayedAvatarName: String? {
        removeAvatar ? nil : avatarFileName
    }

    private var hasAvatar: Bool {
        pendingAvatar != nil || (!removeAvatar && FinFlowAvatarStore.image(named: avatarFileName) != nil)
    }

    private var canSave: Bool {
        !nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving
    }

    var body: some View {
        NavigationStack {
            Form {
                avatarSection
                identitySection
                optionalSection
                clearSection
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("编辑个人资料")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .accessibilityIdentifier("editProfile.cancel")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        save()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                    .accessibilityIdentifier("editProfile.save")
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .overlay {
                if isSaving {
                    ProfileSavingView()
                }
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .birthday:
                    BirthdayPickerSheet(birthday: $birthday)
                case .country:
                    CountryPickerSheet(selectedCode: $countryCode)
                case .timezone:
                    TimezonePickerSheet(identifier: $timezoneIdentifier)
                case .email:
                    EmailChangeSheet()
                case .crop(let source):
                    FinFlowAvatarCropView(image: source.image) { cropped in
                        pendingAvatar = cropped
                        removeAvatar = false
                    }
                }
            }
            .alert(
                "操作未完成",
                isPresented: Binding(
                    get: { errorKey != nil },
                    set: { if !$0 { errorKey = nil } }
                )
            ) {
                Button("好", role: .cancel) {}
            } message: {
                if let errorKey {
                    Text(LocalizedStringKey(errorKey))
                }
            }
            .confirmationDialog(
                "清除选填资料",
                isPresented: $showClearConfirm,
                titleVisibility: .visible
            ) {
                Button("清除", role: .destructive) {
                    clearOptionalFields()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将清除头像、生日、国家或地区、城市、时区和简介。昵称和邮箱会保留。")
            }
            .onAppear {
                loadIfNeeded()
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                isLoadingPhoto = true
                errorKey = nil
                Task {
                    do {
                        if let data = try await item.loadTransferable(type: Data.self),
                           let image = UIImage(data: data) {
                            photoItem = nil
                            isLoadingPhoto = false
                            activeSheet = .crop(FinFlowCropSource(image: image))
                        } else {
                            photoItem = nil
                            isLoadingPhoto = false
                            errorKey = "无法读取所选照片"
                        }
                    } catch {
                        photoItem = nil
                        isLoadingPhoto = false
                        errorKey = "无法读取所选照片"
                    }
                }
            }
            .onChange(of: bio) { _, value in
                if value.count > 200 {
                    bio = String(value.prefix(200))
                }
            }
        }
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    // MARK: Sections

    private var avatarSection: some View {
        Section {
            VStack(spacing: 14) {
                avatarPreview

                HStack(spacing: 22) {
                    PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                        Text("更换头像")
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.brandInk)
                            .frame(minHeight: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoadingPhoto || isSaving)
                    .accessibilityIdentifier("editProfile.changeAvatar")

                    if hasAvatar {
                        Button {
                            FinFlowHaptics.selection()
                            pendingAvatar = nil
                            removeAvatar = true
                        } label: {
                            Text("移除头像")
                                .font(FinFlowFont.label)
                                .foregroundStyle(FinFlowColor.expense)
                                .frame(minHeight: 40)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(isSaving)
                        .accessibilityIdentifier("editProfile.removeAvatar")
                    }
                }

                if isLoadingPhoto {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private var avatarPreview: some View {
        if let pendingAvatar {
            Image(uiImage: pendingAvatar)
                .resizable()
                .scaledToFill()
                .frame(width: 108, height: 108)
                .clipShape(Circle())
                .overlay { Circle().strokeBorder(FinFlowColor.hairline, lineWidth: 0.7) }
        } else {
            FinFlowAvatarView(
                fileName: displayedAvatarName,
                fallbackInitial: String(nickname.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1)),
                size: 108
            )
        }
    }

    private var identitySection: some View {
        Section {
            HStack {
                Text("昵称")
                    .foregroundStyle(FinFlowColor.ink)
                TextField("必填", text: $nickname)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(FinFlowColor.ink)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled(false)
                    .accessibilityIdentifier("editProfile.nickname")
            }

            HStack(spacing: 12) {
                Text("邮箱")
                    .foregroundStyle(FinFlowColor.ink)
                Spacer(minLength: 8)
                Text(currentEmail.isEmpty ? L10n.string("未设置") : currentEmail)
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if session.isEmailAccount {
                    Button("更改") {
                        FinFlowHaptics.selection()
                        activeSheet = .email
                    }
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.brandInk)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("editProfile.changeEmail")
                }
            }

            HStack {
                Text("邮箱状态")
                    .foregroundStyle(FinFlowColor.ink)
                Spacer()
                if session.emailVerified {
                    Label("已验证", systemImage: "checkmark.seal.fill")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.brandInk)
                } else {
                    Text("未验证")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                }
            }
        } header: {
            Text("基本资料")
        }
    }

    private var optionalSection: some View {
        Section {
            Button {
                FinFlowHaptics.selection()
                activeSheet = .birthday
            } label: {
                settingRow(title: "生日", value: birthdayLabel)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("editProfile.birthday")

            Button {
                FinFlowHaptics.selection()
                activeSheet = .country
            } label: {
                settingRow(title: "国家或地区", value: countryLabel)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("editProfile.country")

            HStack {
                Text("城市")
                    .foregroundStyle(FinFlowColor.ink)
                TextField("未填写", text: $city)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(FinFlowColor.ink)
                    .textContentType(.addressCity)
                    .textInputAutocapitalization(.words)
                    .accessibilityIdentifier("editProfile.city")
            }

            Button {
                FinFlowHaptics.selection()
                activeSheet = .timezone
            } label: {
                settingRow(title: "时区", value: timezoneLabel)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("editProfile.timezone")

            VStack(alignment: .leading, spacing: 6) {
                Text("个人简介")
                    .foregroundStyle(FinFlowColor.ink)
                ZStack(alignment: .topLeading) {
                    if bio.isEmpty {
                        Text("介绍一下自己")
                            .foregroundStyle(FinFlowColor.textTertiary)
                            .padding(.top, 8)
                            .padding(.leading, 5)
                            .accessibilityHidden(true)
                    }
                    TextEditor(text: $bio)
                        .frame(minHeight: 88)
                        .scrollContentBackground(.hidden)
                        .foregroundStyle(FinFlowColor.ink)
                        .textInputAutocapitalization(.sentences)
                        .accessibilityIdentifier("editProfile.bio")
                }
            }
        } header: {
            Text("选填资料")
        } footer: {
            Text("生日、国家或地区、城市、时区和简介均为选填，只用于展示你的个人资料。国家与城市由你手动选择或填写，FinFlow 不会为此申请定位权限。")
        }
    }

    private var clearSection: some View {
        Section {
            if let errorKey {
                Text(LocalizedStringKey(errorKey))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.expense)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("editProfile.error")
            }

            Button(role: .destructive) {
                FinFlowHaptics.selection()
                showClearConfirm = true
            } label: {
                Text("清除选填资料")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(isSaving)
            .accessibilityIdentifier("editProfile.clearOptional")
        }
    }

    private func settingRow(title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Text(LocalizedStringKey(title))
                .foregroundStyle(FinFlowColor.ink)
            Spacer(minLength: 8)
            Text(value)
                .foregroundStyle(value == L10n.string("未设置") ? FinFlowColor.textTertiary : FinFlowColor.textSecondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(FinFlowColor.textTertiary)
        }
        .contentShape(Rectangle())
    }

    // MARK: Labels

    private var birthdayLabel: String {
        guard let birthday else { return L10n.string("未设置") }
        return birthday.formatted(
            .dateTime.year().month().day().locale(FinFlowLanguage.activeLocale)
        )
    }

    private var countryLabel: String {
        guard let countryCode, let name = FinFlowRegionCatalog.name(for: countryCode) else {
            return L10n.string("未设置")
        }
        return name
    }

    private var timezoneLabel: String {
        if let timezoneIdentifier {
            return timezoneIdentifier
        }
        return L10n.format("跟随系统（%@）", TimeZone.current.identifier)
    }

    // MARK: Load, clear, save

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        if let profile = profiles.first {
            nickname = profile.displayName
            bio = profile.bio ?? ""
            birthday = profile.birthday
            countryCode = profile.countryCode
            city = profile.city ?? ""
            timezoneIdentifier = profile.timezoneIdentifier
            avatarFileName = profile.avatarFileName
        } else {
            nickname = session.signedInNickname ?? ""
        }
    }

    private func clearOptionalFields() {
        if hasAvatar || avatarFileName != nil {
            removeAvatar = true
        }
        pendingAvatar = nil
        birthday = nil
        countryCode = nil
        city = ""
        timezoneIdentifier = nil
        bio = ""
    }

    @MainActor
    private func save() {
        guard canSave else { return }
        let trimmedNickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedNickname.isEmpty else {
            errorKey = "请输入昵称"
            return
        }
        errorKey = nil
        isSaving = true
        let savingStartedAt = Date()

        let profile: UserProfile
        if let existing = profiles.first {
            profile = existing
        } else {
            let created = UserProfile(displayName: trimmedNickname)
            modelContext.insert(created)
            profile = created
        }

        let previousAvatar = profile.avatarFileName
        var nextAvatar = previousAvatar
        if let pendingAvatar {
            nextAvatar = FinFlowAvatarStore.saveAvatar(pendingAvatar)
            if nextAvatar == nil {
                isSaving = false
                errorKey = "头像保存失败，请重试"
                return
            }
        } else if removeAvatar {
            nextAvatar = nil
        }

        let trimmedBio = bio.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCity = city.trimmingCharacters(in: .whitespacesAndNewlines)

        profile.displayName = trimmedNickname
        profile.bio = trimmedBio.isEmpty ? nil : trimmedBio
        profile.birthday = birthday
        profile.countryCode = countryCode
        profile.city = trimmedCity.isEmpty ? nil : trimmedCity
        profile.timezoneIdentifier = timezoneIdentifier
        profile.avatarFileName = nextAvatar

        do {
            try modelContext.save()
        } catch {
            isSaving = false
            errorKey = "保存失败，请稍后重试"
            return
        }

        if let previousAvatar, previousAvatar != nextAvatar {
            FinFlowAvatarStore.delete(named: previousAvatar)
        }
        avatarFileName = nextAvatar
        pendingAvatar = nil
        removeAvatar = false
        session.updateSessionNickname(trimmedNickname)

        guard session.isEmailAccount, session.isAuthServiceConfigured else {
            Task {
                await Self.holdSavingOverlay(since: savingStartedAt)
                isSaving = false
                dismiss()
            }
            return
        }

        let fields: [String: Any] = [
            "nickname": trimmedNickname,
            "bio": trimmedBio,
            "birthday": birthday.map { FinFlowBirthday.string(from: $0) } ?? NSNull(),
            "country": countryCode ?? "",
            "city": trimmedCity,
            "timezone": timezoneIdentifier ?? NSNull()
        ]

        Task {
            var success = false
            var failureKey: String?
            do {
                try await session.updateRemoteProfile(fields: fields)
                success = true
            } catch let error as FinFlowAuthError {
                failureKey = error.isUnauthorized
                    ? "登录已过期，请重新登录"
                    : "已保存到本机，但账号同步失败，请稍后重试"
            } catch {
                failureKey = "已保存到本机，但账号同步失败，请稍后重试"
            }
            await Self.holdSavingOverlay(since: savingStartedAt)
            isSaving = false
            if success {
                dismiss()
            } else {
                errorKey = failureKey
            }
        }
    }

    /// The save can complete before the spring entrance is readable. Keep the
    /// branded loading card on screen briefly so the transition is perceived as
    /// feedback instead of a one-frame flash.
    private static func holdSavingOverlay(since startedAt: Date) async {
        let minimum: TimeInterval = 0.65
        let elapsed = Date().timeIntervalSince(startedAt)
        if elapsed < minimum {
            try? await Task.sleep(nanoseconds: UInt64((minimum - elapsed) * 1_000_000_000))
        }
    }
}

// MARK: - Region catalog

struct FinFlowRegionOption: Identifiable, Equatable {
    let code: String
    let name: String
    var id: String { code }
}

enum FinFlowRegionCatalog {
    static func options(locale: Locale) -> [FinFlowRegionOption] {
        let english = Locale(identifier: "en_US")
        return Locale.Region.isoRegions.compactMap { region in
            let code = region.identifier
            guard code.count == 2, code.allSatisfy(\.isLetter) else { return nil }
            let name = locale.localizedString(forRegionCode: code)
                ?? english.localizedString(forRegionCode: code)
                ?? code
            return FinFlowRegionOption(code: code.uppercased(), name: name)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func name(for code: String) -> String? {
        options(locale: FinFlowLanguage.activeLocale).first { $0.code == code.uppercased() }?.name
    }
}

private struct CountryPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedCode: String?
    @State private var query = ""

    private var options: [FinFlowRegionOption] {
        let all = FinFlowRegionCatalog.options(locale: FinFlowLanguage.activeLocale)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return all }
        return all.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed)
                || $0.code.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        selectedCode = nil
                        dismiss()
                    } label: {
                        HStack {
                            Text("不填写")
                                .foregroundStyle(FinFlowColor.ink)
                            Spacer()
                            if selectedCode == nil {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(FinFlowColor.brandInk)
                            }
                        }
                    }
                }

                Section {
                    ForEach(options) { option in
                        Button {
                            selectedCode = option.code
                            dismiss()
                        } label: {
                            HStack {
                                Text(option.name)
                                    .foregroundStyle(FinFlowColor.ink)
                                Spacer()
                                if selectedCode == option.code {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(FinFlowColor.brandInk)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("国家或地区")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: Text("搜索"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .presentationBackground(FinFlowColor.groupedBackground)
    }
}

private struct TimezonePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var identifier: String?
    @State private var query = ""

    private var identifiers: [String] {
        let all = TimeZone.knownTimeZoneIdentifiers.sorted()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return all }
        return all.filter { $0.localizedCaseInsensitiveContains(trimmed) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        identifier = nil
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("跟随系统")
                                    .foregroundStyle(FinFlowColor.ink)
                                Text(TimeZone.current.identifier)
                                    .font(FinFlowFont.caption)
                                    .foregroundStyle(FinFlowColor.textSecondary)
                            }
                            Spacer()
                            if identifier == nil {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(FinFlowColor.brandInk)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }

                Section {
                    ForEach(identifiers, id: \.self) { zoneID in
                        Button {
                            identifier = zoneID
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(zoneID)
                                        .foregroundStyle(FinFlowColor.ink)
                                    if let zone = TimeZone(identifier: zoneID),
                                       let name = zone.localizedName(for: .standard, locale: FinFlowLanguage.activeLocale) {
                                        Text(name)
                                            .font(FinFlowFont.caption)
                                            .foregroundStyle(FinFlowColor.textSecondary)
                                    }
                                }
                                Spacer()
                                if identifier == zoneID {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(FinFlowColor.brandInk)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("时区")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: Text("搜索"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .presentationBackground(FinFlowColor.groupedBackground)
    }
}

private struct BirthdayPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var birthday: Date?
    @State private var draft: Date

    init(birthday: Binding<Date?>) {
        _birthday = birthday
        let fallback = Calendar.current.date(byAdding: .year, value: -25, to: .now) ?? .now
        _draft = State(initialValue: birthday.wrappedValue ?? fallback)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                DatePicker(
                    "生日",
                    selection: $draft,
                    in: ...Date.now,
                    displayedComponents: .date
                )
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, FinFlowLanguage.activeLocale)
                .padding(.horizontal, 20)

                if birthday != nil {
                    Button(role: .destructive) {
                        birthday = nil
                        dismiss()
                    } label: {
                        Text("清除生日")
                            .font(FinFlowFont.label)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .accessibilityIdentifier("birthday.clear")
                }
            }
            .navigationTitle("生日")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("确定") {
                        birthday = draft
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("birthday.done")
                }
            }
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
        }
        .presentationDetents([.medium])
        .presentationBackground(FinFlowColor.groupedBackground)
    }
}
