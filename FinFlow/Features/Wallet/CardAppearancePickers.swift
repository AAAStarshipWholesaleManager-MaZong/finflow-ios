import PhotosUI
import SwiftUI
import UIKit

// MARK: - Issuer picker

/// Searchable registry of banks/issuers from the FinFlow card kit manifest.
/// Always keeps an explicit "other / custom institution" entry.
struct CardIssuerPickerView: View {
    let selectedIssuerID: String?
    let onSelect: (CardIssuer?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        onSelect(nil)
                        FinFlowHaptics.selection()
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(FinFlowColor.brandInk)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(FinFlowColor.surfaceMuted))

                            VStack(alignment: .leading, spacing: 2) {
                                Text("其他 / 自定义机构")
                                    .font(FinFlowFont.label)
                                    .foregroundStyle(FinFlowColor.ink)
                                Text("列表里没有时可手动填写银行或机构名称")
                                    .font(FinFlowFont.caption)
                                    .foregroundStyle(FinFlowColor.textSecondary)
                            }

                            Spacer(minLength: 8)
                            if selectedIssuerID == nil {
                                checkmark
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                ForEach(CardIssuerRegistry.regions, id: \.self) { region in
                    let matches = CardIssuerRegistry.search(query, region: region)
                    if !matches.isEmpty {
                        Section(region) {
                            ForEach(matches) { issuer in
                                issuerRow(issuer)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "搜索银行名称、缩写或地区"
            )
            .navigationTitle("选择银行")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private func issuerRow(_ issuer: CardIssuer) -> some View {
        Button {
            onSelect(issuer)
            FinFlowHaptics.selection()
            dismiss()
        } label: {
            HStack(spacing: 12) {
                if let logo = issuer.logoAssetName, UIImage(named: logo) != nil {
                    Image(logo)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 32, height: 32)
                } else {
                    Image(systemName: "building.columns.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(FinFlowColor.surfaceMuted))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(issuer.localizedName)
                        .font(FinFlowFont.label)
                        .foregroundStyle(FinFlowColor.ink)
                        .lineLimit(1)
                    Text(issuerSubtitle(issuer))
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                if selectedIssuerID == issuer.id {
                    checkmark
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(issuer.localizedName)，\(issuer.region)")
        .accessibilityAddTraits(selectedIssuerID == issuer.id ? .isSelected : [])
    }

    private func issuerSubtitle(_ issuer: CardIssuer) -> String {
        var parts: [String] = []
        if issuer.nameLocal.caseInsensitiveCompare(issuer.localizedName) != .orderedSame {
            parts.append(issuer.nameLocal)
        }
        parts.append(issuer.displayCode)
        return parts.joined(separator: " · ")
    }

    private var checkmark: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(FinFlowColor.brandInk)
    }
}

// MARK: - Theme picker

/// Eight original card-kit themes plus a user-supplied custom artwork option.
/// The issuer and network marks on the live preview come from the bundled
/// public-source logo assets and the real account fields.
struct CardThemePickerView: View {
    @Binding var selection: CardThemeID
    @Binding var artworkData: Data?

    @Environment(\.dismiss) private var dismiss
    @State private var photoItem: PhotosPickerItem?
    @State private var errorMessage: String?

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(CardThemeID.selectable) { theme in
                            themeTile(theme)
                        }
                    }

                    if selection == .custom {
                        customArtworkControls
                    }
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.groupSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .background(FinFlowColor.background.ignoresSafeArea())
            .navigationTitle("卡面主题")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .onChange(of: photoItem) { _, newItem in
                loadArtwork(newItem)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.background)
    }

    private func themeTile(_ theme: CardThemeID) -> some View {
        let isSelected = selection == theme

        return Button {
            FinFlowHaptics.selection()
            selection = theme
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                Color.clear
                    .aspectRatio(1.585, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .overlay {
                        themeArtwork(theme)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                isSelected ? FinFlowColor.brandInk : FinFlowColor.hairline,
                                lineWidth: isSelected ? 2 : 0.7
                            )
                    }
                    .shadow(color: Color.black.opacity(0.08), radius: 6, y: 3)

                HStack(spacing: 6) {
                    Text(theme.title)
                        .font(FinFlowFont.caption.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(FinFlowColor.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(FinFlowColor.brandInk)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func themeArtwork(_ theme: CardThemeID) -> some View {
        if theme == .custom {
            if let artworkData, let image = UIImage(data: artworkData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [Color(hex: 0x1C2530), Color(hex: 0x0B0D12)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.white.opacity(0.62))
                }
            }
        } else if let assetName = theme.assetName {
            Image(assetName)
                .resizable()
                .scaledToFill()
        } else {
            Color(hex: 0x0B0D12)
        }
    }

    private var customArtworkControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("自定义图片")
                .font(FinFlowFont.label)
                .foregroundStyle(FinFlowColor.ink)

            HStack(spacing: 12) {
                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    Label(
                        artworkData == nil ? "选择图片" : "更换图片",
                        systemImage: "photo.on.rectangle"
                    )
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.brandInk)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(
                        Capsule(style: .continuous)
                            .fill(FinFlowColor.brandInk.opacity(0.10))
                    )
                }
                .accessibilityIdentifier("cardTheme.choosePhoto")

                if artworkData != nil {
                    Button("移除图片", role: .destructive) {
                        artworkData = nil
                        photoItem = nil
                        FinFlowHaptics.selection()
                    }
                    .font(FinFlowFont.caption)
                }
            }

            Text("图片会压缩后仅保存在本机设备。建议使用横向图片，卡面会按 1.585:1 裁切显示。")
                .font(FinFlowFont.caption)
                .foregroundStyle(FinFlowColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if let errorMessage {
                Text(errorMessage)
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.expense)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ffInputCard()
    }

    private func loadArtwork(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task { @MainActor in
            guard
                let data = try? await item.loadTransferable(type: Data.self),
                let image = UIImage(data: data),
                let jpeg = image.jpegData(compressionQuality: 0.72)
            else {
                errorMessage = "图片读取失败，请重试。"
                return
            }
            artworkData = jpeg
            selection = .custom
            errorMessage = nil
            FinFlowHaptics.success()
        }
    }
}
