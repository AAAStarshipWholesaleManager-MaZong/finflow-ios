import SwiftUI
import UIKit

// MARK: - Local avatar storage

enum FinFlowAvatarStore {
    private static let cache = NSCache<NSString, UIImage>()

    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent("FinFlow/Avatars", isDirectory: true)
    }

    static func image(named fileName: String?) -> UIImage? {
        guard let fileName, !fileName.isEmpty else { return nil }
        if let cached = cache.object(forKey: fileName as NSString) {
            return cached
        }
        let url = directory.appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: url), let image = UIImage(data: data) else {
            return nil
        }
        cache.setObject(image, forKey: fileName as NSString)
        return image
    }

    static func saveAvatar(_ image: UIImage) -> String? {
        let square = image.squareCropped(side: 512)
        guard let data = square.jpegData(compressionQuality: 0.86) else { return nil }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let fileName = "avatar-\(UUID().uuidString).jpg"
            try data.write(to: directory.appendingPathComponent(fileName), options: .atomic)
            cache.setObject(square, forKey: fileName as NSString)
            return fileName
        } catch {
            return nil
        }
    }

    static func delete(named fileName: String?) {
        guard let fileName, !fileName.isEmpty else { return }
        cache.removeObject(forKey: fileName as NSString)
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(fileName))
    }

    static func clearCache() {
        cache.removeAllObjects()
    }
}

private extension UIImage {
    /// Center-crops to a square and rasterises at the requested pixel side.
    func squareCropped(side: CGFloat) -> UIImage {
        let aspectFill = max(side / size.width, side / size.height)
        let drawnSize = CGSize(width: size.width * aspectFill, height: size.height * aspectFill)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            draw(
                in: CGRect(
                    x: (side - drawnSize.width) / 2,
                    y: (side - drawnSize.height) / 2,
                    width: drawnSize.width,
                    height: drawnSize.height
                )
            )
        }
    }
}

// MARK: - Avatar view

struct FinFlowAvatarView: View {
    let fileName: String?
    let fallbackInitial: String
    var size: CGFloat = 56

    var body: some View {
        Group {
            if let image = FinFlowAvatarStore.image(named: fileName) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Text(fallbackInitial)
                    .font(.system(size: max(16, size * 0.36), weight: .semibold))
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(FinFlowColor.surfaceMuted)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            Circle().strokeBorder(FinFlowColor.hairline, lineWidth: 0.6)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Crop

struct FinFlowCropSource: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// Square crop with drag and pinch. The crop is rasterised from the original
/// UIImage through the same transform the user sees, so orientation is kept.
struct FinFlowAvatarCropView: View {
    let image: UIImage
    let onCropped: (UIImage) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var gestureZoom: CGFloat = 1
    @State private var dragTranslation: CGSize = .zero

    private let viewportSide: CGFloat = 300
    private let outputSide: CGFloat = 512

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowColor.background.ignoresSafeArea()

                VStack {
                    Spacer(minLength: 12)
                    cropViewport
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 24)
            }
            .navigationTitle("裁剪头像")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .accessibilityIdentifier("avatarCrop.cancel")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        if let cropped = renderCroppedImage() {
                            onCropped(cropped)
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("avatarCrop.done")
                }
            }
        }
        .presentationBackground(FinFlowColor.background)
    }

    private var effectiveZoom: CGFloat {
        min(max(zoom * gestureZoom, 1), 4)
    }

    private var effectiveOffset: CGSize {
        clamp(
            CGSize(width: offset.width + dragTranslation.width, height: offset.height + dragTranslation.height),
            zoom: effectiveZoom
        )
    }

    private var cropViewport: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: viewportSide, height: viewportSide)
            .scaleEffect(effectiveZoom)
            .offset(effectiveOffset)
            .frame(width: viewportSide, height: viewportSide)
            .clipShape(Circle())
            .overlay {
                Circle()
                    .strokeBorder(Color.white.opacity(0.85), lineWidth: 2)
                    .shadow(color: Color.black.opacity(0.20), radius: 10, y: 4)
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        dragTranslation = value.translation
                    }
                    .onEnded { value in
                        let candidate = CGSize(
                            width: offset.width + value.translation.width,
                            height: offset.height + value.translation.height
                        )
                        offset = clamp(candidate, zoom: zoom)
                        dragTranslation = .zero
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        gestureZoom = value
                    }
                    .onEnded { value in
                        zoom = min(max(zoom * value, 1), 4)
                        gestureZoom = 1
                        offset = clamp(offset, zoom: zoom)
                    }
            )
            .accessibilityLabel(L10n.string("头像裁剪预览"))
            .accessibilityAddTraits(.isImage)
    }

    private func clamp(_ candidate: CGSize, zoom: CGFloat) -> CGSize {
        let baseScale = max(viewportSide / image.size.width, viewportSide / image.size.height)
        let totalScale = baseScale * zoom
        let displayedWidth = image.size.width * totalScale
        let displayedHeight = image.size.height * totalScale
        let limitX = max(0, (displayedWidth - viewportSide) / 2)
        let limitY = max(0, (displayedHeight - viewportSide) / 2)
        return CGSize(
            width: min(max(candidate.width, -limitX), limitX),
            height: min(max(candidate.height, -limitY), limitY)
        )
    }

    private func renderCroppedImage() -> UIImage? {
        let factor = outputSide / viewportSide
        let baseScale = max(viewportSide / image.size.width, viewportSide / image.size.height)
        let totalScale = baseScale * zoom
        let drawSize = CGSize(
            width: image.size.width * totalScale * factor,
            height: image.size.height * totalScale * factor
        )
        let drawOrigin = CGPoint(
            x: outputSide / 2 + offset.width * factor - drawSize.width / 2,
            y: outputSide / 2 + offset.height * factor - drawSize.height / 2
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: outputSide, height: outputSide), format: format).image { _ in
            UIColor.black.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: outputSide, height: outputSide))
            image.draw(in: CGRect(origin: drawOrigin, size: drawSize))
        }
    }
}
