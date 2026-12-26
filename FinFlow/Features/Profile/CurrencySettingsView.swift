import SwiftData
import SwiftUI

struct CurrencySettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \UserProfile.createdAt) private var profiles: [UserProfile]

    private let codes = ["CNY", "USD", "EUR", "GBP", "JPY", "RUB", "HKD", "CAD", "AUD", "SGD", "KRW", "CHF"]

    private var selectedCode: String {
        let code = profiles.first?.currencyCode.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return code.isEmpty ? "CNY" : code.uppercased()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(codes, id: \.self) { code in
                        Button {
                            select(code)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(code)
                                        .foregroundStyle(FinFlowColor.ink)
                                    Text(Locale(identifier: FinFlowLanguage.activeLocale.identifier).localizedString(forCurrencyCode: code) ?? code)
                                        .font(FinFlowFont.caption)
                                        .foregroundStyle(FinFlowColor.textSecondary)
                                }
                                Spacer()
                                if selectedCode == code {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(FinFlowColor.brandInk)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("currency.\(code)")
                    }
                } header: {
                    Text("报表货币")
                } footer: {
                    Text("用于首页、统计和报表中汇总金额的展示。账户仍保留各自的原始币种。")
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("报表货币")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private func select(_ code: String) {
        FinFlowHaptics.selection()
        if let profile = profiles.first {
            profile.currencyCode = code
        } else {
            modelContext.insert(UserProfile(displayName: L10n.string("朋友"), currencyCode: code))
        }
        try? modelContext.save()
        dismiss()
    }
}
