import AVFoundation
import PhotosUI
import SwiftUI
import UIKit
import Vision
import VisionKit

/// Native receipt capture flow opened by the Back Tap shortcut / App Intent
/// (`finflow://scan`). On a device with a camera it runs VisionKit's live text
/// scanner; in the Simulator (or when the camera is unavailable) it falls back
/// to recognizing a receipt photo with Vision. The result only pre-fills the
/// existing add-entry sheet and never saves without confirmation.
struct ReceiptScannerView: View {
    let hostColorScheme: ColorScheme

    @Environment(\.dismiss) private var dismiss

    @State private var recognizedLines: [String] = []
    @State private var draft: ReceiptDraft?
    @State private var errorMessage: String?
    @State private var photoItem: PhotosPickerItem?
    @State private var isProcessingPhoto = false
    @State private var showAddSheet = false
    @State private var cameraAuthorized = false
    @State private var didPrepareCamera = false

    private var cameraSupported: Bool {
        DataScannerViewController.isSupported
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if cameraSupported {
                if cameraAuthorized {
                    LiveTextScanner(isPaused: draft != nil) { lines in
                        mergeRecognized(lines)
                    }
                    .ignoresSafeArea()
                } else {
                    cameraPermissionFallback
                }
            } else {
                photoFallback
            }

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                if let draft {
                    resultPanel(draft)
                } else {
                    guidancePanel
                }
            }
        }
        .preferredColorScheme(.dark)
        .task {
            await prepareCameraIfNeeded()
        }
        .onChange(of: photoItem) { _, item in
            loadPhoto(item)
        }
        .sheet(isPresented: $showAddSheet) {
            AddTransactionSheet(
                initialKind: .expense,
                prefilledReceipt: draft,
                onSaved: {
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 350_000_000)
                        dismiss()
                    }
                }
            )
            // The scanner presentation is dark for the camera overlay; the
            // form it opens still follows the app's system appearance.
            .preferredColorScheme(hostColorScheme)
        }
    }

    // MARK: Overlays

    private var topBar: some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.92))
            .accessibilityLabel("关闭小票识别")

            Text("识别小票")
                .font(FinFlowFont.strong)
                .foregroundStyle(.white)
                .accessibilityIdentifier("receiptScanner.title")

            Spacer(minLength: FinFlowLayout.tightSpacing)

            PhotosPicker(selection: $photoItem, matching: .images) {
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial, in: Circle())
                    .contentShape(Circle())
            }
            .accessibilityLabel("从小票照片识别")
            .accessibilityIdentifier("receiptScanner.photoPicker")
        }
        .padding(.horizontal, FinFlowLayout.pageHorizontal)
        .padding(.top, FinFlowLayout.tightSpacing)
        .padding(.bottom, FinFlowLayout.tightSpacing)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.55), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
        )
    }

    @ViewBuilder
    private var guidancePanel: some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.tightSpacing) {
            if cameraSupported && cameraAuthorized {
                Text("将小票放入取景框")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(.white)
                Text("金额识别后会自动出现在这里；也可以从相册选择照片。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(.white.opacity(0.7))
            } else if cameraSupported {
                Text("相机权限未开启")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(.white)
                Text("请在系统设置中允许 FinFlow 使用相机，或从相册选择小票照片。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(.white.opacity(0.7))
            } else {
                Text("从相册选择小票照片")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(.white)
                Text("当前设备没有可用的实时相机，选择一张小票照片即可自动识别金额。")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(.white.opacity(0.7))
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(FinFlowFont.caption)
                    .foregroundStyle(Color(hex: 0xF2B8B8))
                    .padding(.top, FinFlowLayout.microSpacing)
            }

            if isProcessingPhoto {
                HStack(spacing: FinFlowLayout.tightSpacing) {
                    ProgressView()
                        .tint(.white)
                    Text("正在识别小票内容…")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(.white.opacity(0.8))
                }
                .padding(.top, FinFlowLayout.microSpacing)
            }

            HStack(spacing: FinFlowLayout.groupSpacing) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label("选择照片", systemImage: "photo")
                        .font(FinFlowFont.strong)
                        .foregroundStyle(FinFlowColor.onBrand)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(FinFlowColor.brand)
                .accessibilityIdentifier("receiptScanner.choosePhoto")

                Button("手动记账") {
                    showAddSheet = true
                }
                .font(FinFlowFont.strong)
                .buttonStyle(.bordered)
                .controlSize(.large)
                .tint(.white)
            }
            .padding(.top, FinFlowLayout.tightSpacing)
        }
        .padding(FinFlowLayout.pageHorizontal)
        .padding(.vertical, FinFlowLayout.groupSpacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous))
        .padding(.horizontal, FinFlowLayout.groupSpacing)
        .padding(.bottom, FinFlowLayout.groupSpacing)
    }

    private func resultPanel(_ draft: ReceiptDraft) -> some View {
        VStack(alignment: .leading, spacing: FinFlowLayout.groupSpacing) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("识别到一笔支出")
                        .font(FinFlowFont.caption)
                        .foregroundStyle(.secondary)
                    Text(draft.note)
                        .font(FinFlowFont.strong)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
                Spacer(minLength: FinFlowLayout.tightSpacing)
                MoneyText(
                    amount: draft.amount,
                    sign: .none,
                    font: .system(size: 28, weight: .semibold),
                    color: FinFlowColor.ink
                )
                .frame(maxWidth: 170)
            }

            HStack(spacing: FinFlowLayout.groupSpacing) {
                Label(draft.suggestedCategoryName, systemImage: "tag")
                Label(FinFlowFormat.dayTitle(draft.date), systemImage: "calendar")
            }
            .font(FinFlowFont.caption)
            .foregroundStyle(.secondary)

            HStack(spacing: FinFlowLayout.groupSpacing) {
                Button("重新扫描") {
                    resetRecognition()
                }
                .font(FinFlowFont.strong)
                .buttonStyle(.bordered)
                .controlSize(.large)

                Button {
                    showAddSheet = true
                } label: {
                    Label("填入记账", systemImage: "arrow.right")
                        .font(FinFlowFont.strong)
                        .foregroundStyle(FinFlowColor.onBrand)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(FinFlowColor.brand)
                .accessibilityIdentifier("receiptScanner.apply")
            }
        }
        .padding(FinFlowLayout.pageHorizontal)
        .padding(.vertical, FinFlowLayout.groupSpacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: FinFlowRadius.container, style: .continuous))
        .padding(.horizontal, FinFlowLayout.groupSpacing)
        .padding(.bottom, FinFlowLayout.groupSpacing)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    // MARK: Simulator / permission fallbacks

    private var photoFallback: some View {
        VStack(spacing: FinFlowLayout.groupSpacing) {
            Image(systemName: "doc.text.viewfinder")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.white.opacity(0.8))

            Text("拍摄或选择小票")
                .font(FinFlowFont.title)
                .foregroundStyle(.white)

            Text("在 iPhone 上轻点背面两下即可打开这里；实时识别小票金额并填入记账。\n模拟器没有相机，请从相册选择一张小票照片。")
                .font(FinFlowFont.caption)
                .foregroundStyle(.white.opacity(0.68))
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, FinFlowSpacing.lg)

            if let errorMessage {
                Text(errorMessage)
                    .font(FinFlowFont.caption)
                    .foregroundStyle(Color(hex: 0xF2B8B8))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, FinFlowSpacing.lg)
            }

            if isProcessingPhoto {
                ProgressView("正在识别小票内容…")
                    .tint(.white)
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
        .padding(.bottom, 160)
    }

    private var cameraPermissionFallback: some View {
        VStack(spacing: FinFlowLayout.groupSpacing) {
            Image(systemName: "camera")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(.white.opacity(0.8))
            Text("需要相机权限")
                .font(FinFlowFont.title)
                .foregroundStyle(.white)
            Text("允许 FinFlow 使用相机后，才能实时识别小票文字。")
                .font(FinFlowFont.caption)
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
            Button("打开系统设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(FinFlowFont.strong)
            .foregroundStyle(FinFlowColor.onBrand)
            .buttonStyle(.borderedProminent)
            .tint(FinFlowColor.brand)
        }
        .padding(.horizontal, FinFlowSpacing.lg)
        .padding(.bottom, 140)
    }

    // MARK: Camera & photo handling

    @MainActor
    private func prepareCameraIfNeeded() async {
        guard cameraSupported, !didPrepareCamera else { return }
        didPrepareCamera = true

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraAuthorized = true
        case .notDetermined:
            let granted = await withCheckedContinuation { continuation in
                AVCaptureDevice.requestAccess(for: .video) { granted in
                    continuation.resume(returning: granted)
                }
            }
            cameraAuthorized = granted
        default:
            cameraAuthorized = false
        }
    }

    private func mergeRecognized(_ lines: [String]) {
        guard draft == nil else { return }
        var updated = recognizedLines
        for line in lines where !updated.contains(line) {
            updated.append(line)
        }
        guard updated != recognizedLines else { return }
        recognizedLines = updated

        if let parsed = ReceiptParser.parse(lines: updated) {
            withAnimation(FinFlowMotion.quick) {
                draft = parsed
            }
            FinFlowHaptics.success()
        }
    }

    private func resetRecognition() {
        withAnimation(FinFlowMotion.quick) {
            recognizedLines = []
            draft = nil
            errorMessage = nil
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        errorMessage = nil
        isProcessingPhoto = true

        Task { @MainActor in
            defer { isProcessingPhoto = false }
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data),
                  let cgImage = image.cgImage else {
                errorMessage = "照片读取失败，请换一张照片重试。"
                return
            }

            let lines = await recognizeText(in: cgImage)
            guard let parsed = ReceiptParser.parse(lines: lines) else {
                errorMessage = "没有识别到金额，请换一张更清晰的小票照片，或手动记账。"
                return
            }

            recognizedLines = lines
            withAnimation(FinFlowMotion.quick) {
                draft = parsed
            }
            FinFlowHaptics.success()
        }
    }

    private func recognizeText(in cgImage: CGImage) async -> [String] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["zh-Hans", "en-US"]
                request.usesLanguageCorrection = true

                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: [])
                    return
                }

                let lines = (request.results ?? []).compactMap { observation in
                    observation.topCandidates(1).first?.string
                }
                continuation.resume(returning: lines)
            }
        }
    }
}

// MARK: - Live VisionKit scanner

private struct LiveTextScanner: UIViewControllerRepresentable {
    let isPaused: Bool
    let onRecognize: ([String]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onRecognize: onRecognize)
    }

    func makeUIViewController(context: Context) -> ReceiptScannerHostController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.text()],
            qualityLevel: .balanced,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return ReceiptScannerHostController(scanner: scanner)
    }

    func updateUIViewController(_ controller: ReceiptScannerHostController, context: Context) {
        context.coordinator.onRecognize = onRecognize
        controller.setPaused(isPaused)
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onRecognize: ([String]) -> Void

        init(onRecognize: @escaping ([String]) -> Void) {
            self.onRecognize = onRecognize
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didAdd addedItems: [RecognizedItem],
            allItems: [RecognizedItem]
        ) {
            let lines = addedItems.compactMap { item -> String? in
                if case .text(let text) = item {
                    return text.transcript
                }
                return nil
            }
            guard !lines.isEmpty else { return }
            DispatchQueue.main.async {
                self.onRecognize(lines)
            }
        }
    }
}

/// Hosts the DataScanner child controller so scanning can start once the view
/// is actually in the window (and stop while a result card is showing).
private final class ReceiptScannerHostController: UIViewController {
    private let scanner: DataScannerViewController
    private var isPaused = false

    init(scanner: DataScannerViewController) {
        self.scanner = scanner
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        addChild(scanner)
        scanner.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scanner.view)
        NSLayoutConstraint.activate([
            scanner.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scanner.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scanner.view.topAnchor.constraint(equalTo: view.topAnchor),
            scanner.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        scanner.didMove(toParent: self)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !isPaused, !scanner.isScanning {
            try? scanner.startScanning()
        }
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        if paused {
            scanner.stopScanning()
        } else if viewIfLoaded?.window != nil, !scanner.isScanning {
            try? scanner.startScanning()
        }
    }
}
