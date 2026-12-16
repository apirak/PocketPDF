import AppKit
import Combine
import UniformTypeIdentifiers

/// Processes one set of PDFs at a time. Compression is simulated: each result is a copy of the bundled sample PDF.
final class Batch: ObservableObject {
    enum Phase: Equatable {
        case idle, checking, finished
        case compressing(fraction: Double, pageCount: Int)
        case problem(Problem)
    }

    enum Problem: Error {
        case locked, notPDF, unreadable, originalSmaller, diskFull
    }

    enum SimulatedError: String, CaseIterable {
        case originalSmaller = "Original Is Smaller"
        case diskFull = "Disk Full"
        case unwritableFolder = "Unwritable Folder"
    }

    struct SaveFailure: Equatable {
        let file: String
        let folder: String
    }

    @Published private(set) var phase = Phase.idle
    @Published private(set) var files: [URL] = []
    @Published private(set) var index = 0
    @Published private(set) var results: [URL] = []
    @Published private(set) var quality = Quality.balanced
    @Published var saveFailure: SaveFailure?
    @Published var simulatedError: SimulatedError?

    private let openFolder: @MainActor () throws -> URL
    private let stepDuration: Duration
    private var folder: URL?
    private var task: Task<Void, Never>?

    init(openFolder: @escaping @MainActor () throws -> URL = { try OutputFolder.open() }, stepDuration: Duration = .milliseconds(80)) {
        self.openFolder = openFolder
        self.stepDuration = stepDuration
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
        files = urls
        self.quality = quality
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
        NSWorkspace.shared.activateFileViewerSelecting(results)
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
        if let quality { self.quality = quality }
        run()
    }

    private func run() {
        phase = .checking
        task = Task {
            do {
                while index < files.count {
                    try await process(files[index])
                    index += 1
                }
                stop()
            } catch let problem as Problem {
                phase = .problem(problem)
            } catch is CancellationError {
                // stop() or clear() already updated the state.
            } catch {
                saveFailure = SaveFailure(file: files[index].lastPathComponent, folder: folder?.lastPathComponent ?? "")
                stop()
            }
        }
    }

    private func process(_ file: URL) async throws {
        phase = .checking
        let inspection = await Self.inspect(file)
        try await pause(for: stepDuration * 5)
        let pageCount = try inspection.get()

        let steps = 20
        for step in 1...steps {
            phase = .compressing(fraction: Double(step) / Double(steps), pageCount: pageCount)
            try await pause(for: stepDuration)
        }
        results.append(try saveSample(for: file))
    }

    /// A cancel can land after the sleep ends but before this task resumes, so check again.
    private func pause(for duration: Duration) async throws {
        try await Task.sleep(for: duration)
        try Task.checkCancellation()
    }

    @concurrent nonisolated private static func inspect(_ file: URL) async -> Result<Int, Problem> {
        let type = try? file.resourceValues(forKeys: [.contentTypeKey]).contentType
        if let type, !type.conforms(to: .pdf) { return .failure(.notPDF) }
        guard let document = CGPDFDocument(file as CFURL) else { return .failure(.unreadable) }
        guard document.isUnlocked else { return .failure(.locked) }
        guard document.numberOfPages > 0 else { return .failure(.unreadable) }
        return .success(document.numberOfPages)
    }

    private func saveSample(for file: URL) throws -> URL {
        if !hasNextFile, let error = simulatedError {
            simulatedError = nil
            switch error {
            case .originalSmaller: throw Problem.originalSmaller
            case .diskFull: throw Problem.diskFull
            case .unwritableFolder: throw CocoaError(.fileWriteNoPermission)
            }
        }
        guard let folder, let sample = Bundle.main.url(forResource: "PocketPDF-Sample", withExtension: "pdf") else {
            throw CocoaError(.fileNoSuchFile)
        }
        var name = file.deletingPathExtension().lastPathComponent
        // File names are limited to 255 characters. Leave room for the suffix and number.
        while name.utf16.count > 230 { name.removeLast() }
        name += "-sample"
        var copy = 1
        while true {
            let output = folder.appendingPathComponent(copy == 1 ? "\(name).pdf" : "\(name) (\(copy)).pdf")
            // A saved result may have been moved away. Its URL still identifies a row.
            if results.contains(output) { copy += 1; continue }
            do {
                try FileManager.default.copyItem(at: sample, to: output)
                return output
            } catch CocoaError.fileWriteFileExists {
                copy += 1
            } catch CocoaError.fileWriteOutOfSpace {
                throw Problem.diskFull
            }
        }
    }
}
