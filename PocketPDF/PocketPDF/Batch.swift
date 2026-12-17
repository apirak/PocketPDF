import AppKit
import Combine

/// Compresses one set of PDFs at a time.
final class Batch: ObservableObject {
    enum Phase: Equatable {
        case idle, checking, finished
        case compressing(done: Int, pageCount: Int)
        case problem(Problem)
    }

    nonisolated enum Problem: Error, Equatable {
        case locked, notPDF, unreadable, pageTooLarge, diskFull
        case originalSmaller(Sizes)
    }

    /// File sizes in bytes.
    nonisolated struct Sizes: Equatable {
        let original: Int
        let copy: Int
    }

    struct SavedPDF {
        let url: URL
        let sizes: Sizes
        let preview: ResultPreview
    }

    struct SaveFailure: Equatable {
        let file: String
        let folder: String
    }

    @Published private(set) var phase = Phase.idle
    @Published private(set) var files: [URL] = []
    @Published private(set) var index = 0
    @Published private(set) var results: [SavedPDF] = []
    @Published private(set) var quality = Quality.balanced
    @Published var saveFailure: SaveFailure?

    private let openFolder: @MainActor () throws -> URL
    /// Read when work starts, so moving a slider in Settings doesn't affect files already in progress.
    private(set) var settings = Quality.balanced.settings
    private var folder: URL?
    private var task: Task<Void, Never>?

    init(openFolder: @escaping @MainActor () throws -> URL = { try OutputFolder.open() }) {
        self.openFolder = openFolder
    }

    var canStart: Bool { phase == .idle && saveFailure == nil }
    var hasNextFile: Bool { index + 1 < files.count }

    func start(_ urls: [URL], quality: Quality = .current) {
        guard canStart, !urls.isEmpty else { return }
        do {
            folder = try openFolder()
        } catch {
            saveFailure = SaveFailure(file: urls[0].lastPathComponent, folder: OutputFolder.name)
            return
        }
        if let folder { removeAbandonedFiles(in: folder) }
        files = urls
        self.quality = quality
        settings = quality.settings
        run()
    }

    /// Ends the batch and keeps the files that were already saved.
    func stop() {
        task?.cancel()
        if results.isEmpty { clear() } else { phase = .finished }
    }

    func clear() {
        task?.cancel()
        files = []
        results = []
        index = 0
        // Held until now because dragging a result needs access to its folder.
        folder?.stopAccessingSecurityScopedResource()
        folder = nil
        phase = .idle
    }

    func showInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting(results.map(\.url))
    }

    func skipFile() {
        index += 1
        run()
    }

    func replaceFile(with url: URL) {
        files[index] = url
        run()
    }

    func retry(quality: Quality? = nil) {
        if let quality {
            self.quality = quality
            settings = quality.settings
        }
        run()
    }

    private func run() {
        phase = .checking
        task = Task {
            do {
                // Cancel can arrive before this task takes its first step.
                try Task.checkCancellation()
                while index < files.count {
                    try await process(files[index])
                    index += 1
                }
                stop()
            } catch {
                // stop() or clear() already updated the state, whatever the engine was doing at the time.
                guard !Task.isCancelled else { return }
                if let problem = error as? Problem {
                    phase = .problem(problem)
                } else if case CocoaError.fileWriteOutOfSpace = error {
                    phase = .problem(.diskFull)
                } else {
                    saveFailure = SaveFailure(file: files[index].lastPathComponent, folder: folder?.lastPathComponent ?? "")
                    stop()
                }
            }
        }
    }

    private func process(_ file: URL) async throws {
        guard let folder else { throw CocoaError(.fileNoSuchFile) }
        phase = .checking
        // Clear can end the batch's own access before this task has removed its unfinished file.
        let hasAccess = folder.startAccessingSecurityScopedResource()
        defer { if hasAccess { folder.stopAccessingSecurityScopedResource() } }

        guard let originalSize = try? Self.size(of: file) else { throw Problem.unreadable }
        // Written next to the result, so that publishing it is a rename and never leaves half a file.
        let partial = folder.appendingPathComponent(Self.partialPrefix + UUID().uuidString)
        try Data().write(to: partial, options: .withoutOverwriting)
        defer { try? FileManager.default.removeItem(at: partial) }

        let preview = ResultPreview()
        let pageCount = try await Compressor.compress(
            file, to: FileHandle(forWritingTo: partial), settings: settings, firstPageJPEG: preview.load
        ) { done, pageCount in
            guard !Task.isCancelled else { return }
            phase = .compressing(done: done, pageCount: pageCount)
        }
        try Task.checkCancellation()
        guard CGPDFDocument(partial as CFURL)?.numberOfPages == pageCount else { throw CocoaError(.fileWriteUnknown) }
        let sizes = try Sizes(original: originalSize, copy: Self.size(of: partial))
        guard sizes.copy < sizes.original else { throw Problem.originalSmaller(sizes) }
        results.append(SavedPDF(url: try publish(partial, for: file, in: folder), sizes: sizes, preview: preview))
    }

    private static func size(of file: URL) throws -> Int {
        try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int ?? 0
    }

    /// Renames a finished file to `<name>-small.pdf`, or to a numbered name if that one is taken.
    private func publish(_ partial: URL, for file: URL, in folder: URL) throws -> URL {
        var name = file.deletingPathExtension().lastPathComponent
        // File names are limited to 255 characters. Leave room for the suffix and number.
        while name.utf16.count > 230 { name.removeLast() }
        name += "-small"
        var copy = 1
        while true {
            let output = folder.appendingPathComponent(copy == 1 ? "\(name).pdf" : "\(name) (\(copy)).pdf")
            // A saved result may have been moved away. Its URL still identifies a row.
            if results.contains(where: { $0.url == output }) { copy += 1; continue }
            do {
                try FileManager.default.moveItem(at: partial, to: output)
                return output
            } catch CocoaError.fileWriteFileExists {
                copy += 1
            }
        }
    }

    private static let partialPrefix = ".PocketPDF-partial-"

    /// Removes unfinished files left by a crash, or by quitting during compression.
    private func removeAbandonedFiles(in folder: URL) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names where name.hasPrefix(Self.partialPrefix) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}
