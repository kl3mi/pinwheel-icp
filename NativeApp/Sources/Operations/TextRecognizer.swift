import CoreGraphics
import Foundation
import PDFKit
import Vision

/// On-device text recognition with Apple's Vision framework.
enum TextRecognizer {
    static func recognize(_ image: CGImage) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }

    /// Uses a page's own text when it has any, and recognizes scanned pages.
    static func text(ofPDF url: URL, progress: (Double) -> Void = { _ in }) throws -> String {
        let document = try PDFOps.document(url)
        var pages: [String] = []
        for index in 0..<document.pageCount {
            try Task.checkCancellation()
            guard let page = document.page(at: index) else { continue }
            var content = (page.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if content.isEmpty, let image = PDFRenderer.render(page: page, dpi: 200) {
                content = try recognize(image)
            }
            if !content.isEmpty { pages.append(content) }
            progress(Double(index + 1) / Double(document.pageCount))
        }
        return pages.joined(separator: "\n\n")
    }

    static func text(of url: URL) throws -> String {
        if FileFormat.detect(url) == .pdf { return try text(ofPDF: url) }
        return try recognize(ImageIOBridge.load(url))
    }
}
