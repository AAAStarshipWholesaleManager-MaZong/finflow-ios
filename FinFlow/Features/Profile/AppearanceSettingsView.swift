import SwiftUI

struct AppearanceSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("finflow.appearance") private var appearanceRaw = FinFlowAppearance.system.rawValue

    /// Changing theme is a whole-screen change, so let the new look expand
    /// from the middle instead of swapping the window in one frame.
    private var appearanceSelection: Binding<String> {
        Binding(
            get: { appearanceRaw },
            set: { newValue in
                guard newValue != appearanceRaw else { return }
                FinFlowScreenReveal.shared.perform {
                    appearanceRaw = newValue
                }
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("主题", selection: appearanceSelection) {
                        ForEach(FinFlowAppearance.allCases) { appearance in
                            Text(LocalizedStringKey(appearance.title)).tag(appearance.rawValue)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    .accessibilityIdentifier("appearance.picker")
                } header: {
                    Text("主题")
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("外观")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(24)
            .presentationBackground(FinFlowColor.groupedBackground)
        }
    }
}

struct FinFlowLanguageMenu: View {
    @AppStorage(FinFlowLanguage.storageKey) private var languageRaw = FinFlowLanguage.defaultLanguage.rawValue

    var body: some View {
        Menu {
            ForEach(FinFlowLanguage.allCases) { language in
                Button {
                    languageRaw = language.rawValue
                } label: {
                    Text(LocalizedStringKey(language.displayName))
                }
            }
        } label: {
            Image(systemName: "globe")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(FinFlowColor.ink)
                .frame(width: 38, height: 38)
                .ffGlassCircle(interactive: true)
        }
        .accessibilityLabel("语言")
        .accessibilityIdentifier("language.menu")
    }
}

struct LanguageSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(FinFlowLanguage.storageKey) private var languageRaw = FinFlowLanguage.defaultLanguage.rawValue
    @AppStorage(FinFlowRegion.storageKey) private var regionCode = ""

    private var regionLabel: String {
        guard !regionCode.isEmpty else { return "跟随系统" }
        return FinFlowRegionCatalog.name(for: regionCode) ?? regionCode
    }

    /// Language changes rebuild the whole shell (`.id(languageRaw)`), so mask
    /// the switch with the same expanding circular reveal as the theme.
    private var languageSelection: Binding<String> {
        Binding(
            get: { languageRaw },
            set: { newValue in
                guard newValue != languageRaw else { return }
                FinFlowScreenReveal.shared.perform {
                    languageRaw = newValue
                }
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("语言", selection: languageSelection) {
                        ForEach(FinFlowLanguage.allCases) { language in
                            Text(LocalizedStringKey(language.displayName)).tag(language.rawValue)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    .accessibilityIdentifier("language.picker")
                } header: {
                    Text("语言")
                }

                Section {
                    NavigationLink {
                        RegionSettingsListView()
                    } label: {
                        HStack {
                            Text("地区")
                                .foregroundStyle(FinFlowColor.ink)
                            Spacer()
                            Text(LocalizedStringKey(regionLabel))
                                .foregroundStyle(FinFlowColor.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .accessibilityIdentifier("region.row")
                } header: {
                    Text("地区")
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("语言与地区")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(24)
            .presentationBackground(FinFlowColor.groupedBackground)
        }
    }
}

private struct RegionSettingsListView: View {
    @AppStorage(FinFlowRegion.storageKey) private var regionCode = ""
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

    private var systemRegionName: String {
        let code = Locale.current.region?.identifier.uppercased() ?? ""
        return FinFlowRegionCatalog.name(for: code) ?? code
    }

    var body: some View {
        List {
            Section {
                Button {
                    regionCode = ""
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("跟随系统")
                                .foregroundStyle(FinFlowColor.ink)
                            if !systemRegionName.isEmpty {
                                Text(systemRegionName)
                                    .font(FinFlowFont.caption)
                                    .foregroundStyle(FinFlowColor.textSecondary)
                            }
                        }
                        Spacer()
                        if regionCode.isEmpty {
                            Image(systemName: "checkmark")
                                .foregroundStyle(FinFlowColor.brandInk)
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            Section {
                ForEach(options) { option in
                    Button {
                        regionCode = option.code
                    } label: {
                        HStack {
                            Text(option.name)
                                .foregroundStyle(FinFlowColor.ink)
                            Spacer()
                            if regionCode == option.code {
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
        .navigationTitle("地区")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: Text("搜索"))
    }
}
