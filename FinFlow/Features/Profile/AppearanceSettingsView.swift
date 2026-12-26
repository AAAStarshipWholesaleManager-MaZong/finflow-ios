import SwiftUI

struct AppearanceSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("finflow.appearance") private var appearanceRaw = FinFlowAppearance.system.rawValue

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("主题", selection: $appearanceRaw) {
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

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("语言", selection: $languageRaw) {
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
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(24)
            .presentationBackground(FinFlowColor.groupedBackground)
        }
    }
}
