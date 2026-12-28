import PhotosUI
import SwiftUI
import UIKit

// MARK: - Profile background

enum FinFlowProfileBackground {
    static let storageKey = "finflow.profileBackgroundData"
}

/// Full-screen background for the Profile tab. With no custom image it is a
/// slow, flowing pool of cold blue / cyan / violet light over the page colour.
/// A user-picked photo replaces it and gets a legibility scrim. Reduce Motion
/// renders a single still frame.
struct ProfileFlowBackground: View {
    let imageData: Data?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                    .clipped()
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color.black.opacity(0.42), Color.black.opacity(0.18), Color.black.opacity(0.52)]
                        : [Color.white.opacity(0.30), Color.white.opacity(0.10), Color.white.opacity(0.42)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                flowingLight
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// Default profile backdrop: slow soft light pools over a cool wash, with
    /// no line art. The four blobs drift on different periods so the color
    /// feels liquid without competing with the content.
    private var flowingLight: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                draw(in: &context, size: size, time: time)
            }
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let width = max(size.width, 1)
        let height = max(size.height, 1)
        let rect = CGRect(origin: .zero, size: size)

        let baseColors: [Color] = colorScheme == .dark
            ? [Color(hex: 0x060A12), Color(hex: 0x0A1220), Color(hex: 0x05070C)]
            : [Color(hex: 0xEEF3FB), Color(hex: 0xF6F8FC), Color(hex: 0xE7EEF8)]
        context.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(colors: baseColors),
                startPoint: .zero,
                endPoint: CGPoint(x: width * 0.35, y: height)
            )
        )

        context.blendMode = colorScheme == .dark ? .plusLighter : .normal
        let strength: Double = colorScheme == .dark ? 1.0 : 0.85

        // Four light pools drifting along slow Lissajous paths. The different
        // periods keep the motion from ever repeating in an obvious loop.
        let blobs: [(color: UInt32, speed: Double, phase: Double, radius: CGFloat)] = [
            (0x3B7DFF, 0.17, 0.0, 0.62),
            (0x36C6FF, 0.13, 1.7, 0.52),
            (0x7C6CFF, 0.11, 3.1, 0.46),
            (0x2FA8FF, 0.09, 4.4, 0.42)
        ]

        for (index, blob) in blobs.enumerated() {
            let phase = Double(index) * 1.31 + blob.phase
            let x = width * CGFloat(0.5 + 0.42 * sin(time * blob.speed + phase))
            let y = height * CGFloat(0.34 + 0.34 * cos(time * blob.speed * 0.83 + phase * 1.4))
            let radius = max(width, height) * blob.radius
            let center = CGPoint(x: x, y: y)
            let oval = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
            let colors: [Color] = colorScheme == .dark
                ? [
                    Color(hex: blob.color).opacity(0.34 * strength),
                    Color(hex: blob.color).opacity(0.10 * strength),
                    .clear
                ]
                : [
                    Color(hex: blob.color).opacity(0.20 * strength),
                    Color(hex: blob.color).opacity(0.07 * strength),
                    .clear
                ]
            context.fill(
                Path(ellipseIn: oval),
                with: .radialGradient(
                    Gradient(colors: colors),
                    center: center,
                    startRadius: 0,
                    endRadius: radius
                )
            )
        }
        context.blendMode = .normal
    }
}

// MARK: - Semicircular header panel

/// Panel with a true semicircular top: the top edge is a half circle of
/// radius width / 2, the sides continue straight down and the bottom corners
/// use a small continuous radius. The centered avatar sits on top of the arch.
struct ProfileArchShape: Shape {
    var bottomRadius: CGFloat = 32
    /// Height of the shallow curved shoulder at the top. A small dome reads as
    /// a soft glass sheet instead of a heavy half-circle.
    var domeHeight: CGFloat = 28

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let dome = min(domeHeight, rect.height * 0.35, w * 0.18)
        let bottom = max(0, min(bottomRadius, w / 2, max(0, (rect.height - dome) / 2)))
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - bottom))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + dome))
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.minY),
            control1: CGPoint(x: rect.minX + w * 0.16, y: rect.minY + dome),
            control2: CGPoint(x: rect.minX + w * 0.30, y: rect.minY)
        )
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + dome),
            control1: CGPoint(x: rect.minX + w * 0.70, y: rect.minY),
            control2: CGPoint(x: rect.minX + w * 0.84, y: rect.minY + dome)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottom))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - bottom, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX + bottom, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - bottom),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        path.closeSubpath()
        return path
    }
}

/// The arch-shaped glass board behind the centered avatar, name and email.
struct ProfileArchPanel<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity)
            .background {
                ProfileArchShape()
                    .fill(.ultraThinMaterial)
                    .overlay {
                        ProfileArchShape()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(hex: 0x5E9EFF).opacity(0.16),
                                        Color(hex: 0x36C6FF).opacity(0.05),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                    .overlay {
                        ProfileArchShape()
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.55),
                                        Color(hex: 0x8FC2FF).opacity(0.28),
                                        Color.white.opacity(0.06)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.9
                            )
                    }
                    .shadow(color: Color.black.opacity(0.12), radius: 22, y: 10)
            }
            .clipShape(ProfileArchShape())
    }
}

// MARK: - Background picker

struct ProfileBackgroundSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(FinFlowProfileBackground.storageKey) private var backgroundData: Data?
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
                        optionTile(title: "流动", identifier: "background.flow", selected: backgroundData == nil) {
                            ProfileFlowBackground(imageData: nil)
                                .frame(height: 150)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        } action: {
                            backgroundData = nil
                            photoItem = nil
                            errorMessage = nil
                        }

                        optionTile(
                            title: "自选图片",
                            identifier: "background.custom",
                            selected: backgroundData != nil
                        ) {
                            ZStack {
                                if let backgroundData, let image = UIImage(data: backgroundData) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                } else {
                                    LinearGradient(
                                        colors: [Color(hex: 0x1C2530), Color(hex: 0x0B0D12)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                    Image(systemName: "photo.on.rectangle.angled")
                                        .font(.system(size: 22, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.72))
                                }
                            }
                            .frame(height: 150)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        } action: {
                            errorMessage = nil
                        }
                    }

                    PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                        Label(
                            backgroundData == nil ? "选择图片" : "更换图片",
                            systemImage: "photo.on.rectangle"
                        )
                        .font(FinFlowFont.strong)
                        .foregroundStyle(FinFlowColor.brandInk)
                        .padding(.horizontal, 16)
                        .frame(height: 44)
                        .background(
                            Capsule(style: .continuous)
                                .fill(FinFlowColor.brandInk.opacity(0.10))
                        )
                    }
                    .accessibilityIdentifier("background.choosePhoto")

                    if let errorMessage {
                        Text(LocalizedStringKey(errorMessage))
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }
                }
                .padding(.horizontal, FinFlowLayout.pageHorizontal)
                .padding(.top, FinFlowLayout.groupSpacing)
                .padding(.bottom, FinFlowLayout.moduleSpacing)
            }
            .background(FinFlowColor.background.ignoresSafeArea())
            .navigationTitle("我的背景")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("background.done")
                }
            }
            .onChange(of: photoItem) { _, newItem in
                load(newItem)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(FinFlowColor.background)
    }

    private func optionTile<Preview: View>(
        title: String,
        identifier: String,
        selected: Bool,
        @ViewBuilder preview: () -> Preview,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            FinFlowHaptics.selection()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                preview()
                    .frame(maxWidth: .infinity)
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(
                                selected ? FinFlowColor.brandInk : FinFlowColor.hairline,
                                lineWidth: selected ? 2.2 : 0.8
                            )
                    }
                    .overlay(alignment: .topTrailing) {
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(FinFlowColor.brandInk)
                                .background(Circle().fill(Color.white.opacity(0.9)))
                                .padding(8)
                        }
                    }
                Text(LocalizedStringKey(title))
                    .font(FinFlowFont.caption.weight(.medium))
                    .foregroundStyle(FinFlowColor.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func load(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task { @MainActor in
            guard
                let data = try? await item.loadTransferable(type: Data.self),
                let image = UIImage(data: data)
            else {
                errorMessage = "图片读取失败，请重试。"
                return
            }
            let resized = image.resizedForBackground(maxSide: 1600)
            guard let jpeg = resized.jpegData(compressionQuality: 0.78) else {
                errorMessage = "图片读取失败，请重试。"
                return
            }
            backgroundData = jpeg
            errorMessage = nil
            FinFlowHaptics.success()
        }
    }
}

private extension UIImage {
    func resizedForBackground(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide, longest > 0 else { return self }
        let scale = maxSide / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
