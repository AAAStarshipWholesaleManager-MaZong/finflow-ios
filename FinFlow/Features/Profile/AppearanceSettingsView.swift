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
                            Text(appearance.title).tag(appearance.rawValue)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    .accessibilityIdentifier("appearance.picker")
                } header: {
                    Text("Theme")
                } footer: {
                    Text("跟随系统会使用 iOS 当前的浅色或深色外观。手动选择只影响 FinFlow，不会改变系统设置。Wallet 卡片的主题颜色由账户类型决定，不随页面外观改变。")
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("Theme")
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
