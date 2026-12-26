import SwiftUI

private enum AboutSheet: String, Identifiable {
    case privacy
    case terms

    var id: String { rawValue }
}

struct AboutFinFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var activeSheet: AboutSheet?

    private var versionLabel: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        if build.isEmpty || build == version {
            return L10n.format("版本 %@", version)
        }
        return L10n.format("版本 %@（%@）", version, build)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 12) {
                        Image("LaunchMark")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 82, height: 82)
                            .accessibilityHidden(true)
                        Text("FinFlow")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(FinFlowColor.ink)
                        Text(versionLabel)
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                }
                .listRowBackground(Color.clear)

                Section {
                    Button {
                        activeSheet = .terms
                    } label: {
                        linkRow(title: "用户协议")
                    }
                    .buttonStyle(.plain)
                    Button {
                        activeSheet = .privacy
                    } label: {
                        linkRow(title: "隐私政策")
                    }
                    .buttonStyle(.plain)
                }

                Section {
                    Text("© 2026 FinFlow")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textTertiary)
                        .frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("关于 FinFlow")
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
                case .terms:
                    FinFlowLegalDocumentView(kind: .termsOfUse)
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
}
