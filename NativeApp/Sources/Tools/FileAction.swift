import AppKit
import CryptoKit

enum FileAction: String, CaseIterable, Hashable {
    case text = "Copy Text", zip = "Zip", copy = "Copy Files", paths = "Copy Paths", duplicate = "Duplicate", hash = "SHA-256"

    /// `count` includes files whose format was not recognized.
    func applies(to formats: [FileFormat], count: Int) -> Bool {
        guard self == .text else { return true }
        return formats.count == count && formats.allSatisfy { $0 == .pdf || $0.category == .image }
    }

    var symbol: String {
        switch self {
        case .text: return "text.viewfinder"
        case .zip: return "doc.zipper"
        case .copy: return "doc.on.doc"
        case .paths: return "link"
        case .duplicate: return "plus.square.on.square"
        case .hash: return "number"
        }
    }

    static func duplicateFiles(_ urls: [URL]) throws -> [URL] {
        try urls.map { source in
            let destination = ConversionMatrix.uniqueURL(directory: source.deletingLastPathComponent(), baseName: source.deletingPathExtension().lastPathComponent, suffix: "copy", ext: source.pathExtension)
            try FileManager.default.copyItem(at: source, to: destination)
            return destination
        }
    }

    static func zipFiles(_ urls: [URL], to destination: URL) async throws {
        // -j stores plain file names, -X leaves out Mac-only attributes.
        let result = try await Shell.run("/usr/bin/zip", ["-j", "-X", "-q", destination.path] + urls.map(\.path))
        guard result.succeeded else {
            try? FileManager.default.removeItem(at: destination)
            try Task.checkCancellation()
            throw OpenTangerineError.toolFailed("zip", result.stderr.isEmpty ? result.stdout : result.stderr)
        }
    }

    static func hashReport(_ urls: [URL]) throws -> String {
        try urls.map { url in
            let values = try url.resourceValues(forKeys: [.isRegularFileKey])
            guard values.isRegularFile == true else { throw OpenTangerineError.unreadable(url) }
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            var hash = SHA256()
            while let data = try file.read(upToCount: 1_048_576), !data.isEmpty {
                try Task.checkCancellation()
                hash.update(data: data)
            }
            return hash.finalize().map { String(format: "%02x", $0) }.joined() + "  " + url.lastPathComponent
        }.joined(separator: "\n")
    }
    @MainActor func run(_ urls: [URL]) {
        switch self {
        case .text:
            let job = Job(title: "Copying text", detail: urls.count == 1 ? urls[0].lastPathComponent : "\(urls.count) files", symbol: symbol)
            JobRunner.shared.enqueue(job) { progress in
                var parts: [String] = []
                for (index, url) in urls.enumerated() {
                    try Task.checkCancellation()
                    let text = try TextRecognizer.text(of: url)
                    if !text.isEmpty { parts.append(text) }
                    progress(Double(index + 1) / Double(urls.count))
                }
                guard !parts.isEmpty else { throw OpenTangerineError.invalidInput("No text was found.") }
                let result = parts.joined(separator: "\n\n")
                await MainActor.run {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(result, forType: .string)
                    job.summary = "Ready to paste"
                }
                return []
            }
        case .zip:
            let directory = AppSettings.shared.outputLocation.directory(for: urls[0])
            let name = urls.count == 1 ? urls[0].deletingPathExtension().lastPathComponent : "Archive"
            let destination = ConversionMatrix.uniqueURL(directory: directory, baseName: name, suffix: "", ext: "zip")
            JobRunner.shared.run(title: "Zipping", detail: urls.count == 1 ? urls[0].lastPathComponent : "\(urls.count) files", symbol: symbol) { _ in
                try await Self.zipFiles(urls, to: destination)
                return [destination]
            }
        case .copy:
            NSPasteboard.general.clearContents()
            NSPasteboard.general.writeObjects(urls as [NSURL])
        case .paths:
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(urls.map(\.path).joined(separator: "\n"), forType: .string)
        case .duplicate:
            JobRunner.shared.run(title: "Duplicate", detail: "\(urls.count) files") { _ in
                try Self.duplicateFiles(urls)
            }
        case .hash:
            Task {
                do {
                    let report = try await Task.detached(priority: .userInitiated) {
                        try Self.hashReport(urls)
                    }.value
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(report, forType: .string)
                    NSApp.activate(ignoringOtherApps: true)
                    let alert = NSAlert()
                    alert.messageText = "SHA-256 copied"
                    alert.informativeText = report
                    alert.runModal()
                } catch {
                    let alert = NSAlert(error: error)
                    alert.runModal()
                }
            }
        }
    }
}
