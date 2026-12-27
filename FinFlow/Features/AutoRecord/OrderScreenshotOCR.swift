import UIKit
import Vision

enum ScreenshotParseError: Error, Equatable {
    case invalidImage
    case noText

    var message: String {
        switch self {
        case .invalidImage: "图片无法读取"
        case .noText: "截图没有识别到文字"
        }
    }
}

protocol ScreenshotParser {
    func parse(imageData: Data, sourceApp: String?) async throws -> OrderParseResult
}

/// On-device Vision OCR for payment result / order screenshots. The image is
/// processed locally with `VNRecognizeTextRequest` (no upload), the recognized
/// text is passed through `FinFlowOrderTextParser`, and only redacted text and
/// a hash are ever persisted by the coordinator.
struct FinFlowOrderScreenshotParser: ScreenshotParser {
    func parse(imageData: Data, sourceApp: String? = nil) async throws -> OrderParseResult {
        guard let image = UIImage(data: imageData), let cgImage = image.cgImage else {
            throw ScreenshotParseError.invalidImage
        }
        let text = try await Self.recognizeText(in: cgImage)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ScreenshotParseError.noText
        }
        return try FinFlowOrderTextParser.parse(text, sourceApp: sourceApp)
    }

    static func recognizeText(in cgImage: CGImage) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                let sorted = observations.sorted { lhs, rhs in
                    if abs(lhs.boundingBox.midY - rhs.boundingBox.midY) > 0.015 {
                        return lhs.boundingBox.midY > rhs.boundingBox.midY
                    }
                    return lhs.boundingBox.minX < rhs.boundingBox.minX
                }
                let lines = sorted.compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["zh-Hans", "en-US"]
            request.minimumTextHeight = 0.008
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}
