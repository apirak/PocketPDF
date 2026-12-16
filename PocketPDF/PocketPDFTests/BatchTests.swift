import PDFKit
import XCTest
@testable import PocketPDF

@MainActor final class BatchTests: XCTestCase {
    private var root: URL!
    private var output: URL!
    private var batch: Batch!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        output = root.appendingPathComponent("out")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        batch = Batch(openFolder: { [output] in output! })
    }

    override func tearDown() async throws {
        batch.clear()
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: output.path)
        try FileManager.default.removeItem(at: root)
    }

    func testSavesEachFileAndNumbersDuplicateNames() async throws {
        let input = try pdf("a.pdf")
        let original = try Data(contentsOf: input)
        batch.start([input, input], quality: .high)
        XCTAssertFalse(batch.canStart)
        await wait { self.batch.phase == .finished }
        XCTAssertEqual(batch.results.map(\.url.lastPathComponent), ["a-small.pdf", "a-small (2).pdf"])
        XCTAssertTrue(batch.results.allSatisfy { PDFDocument(url: $0.url)?.pageCount == 1 })
        XCTAssertEqual(try Data(contentsOf: input), original)
        XCTAssertEqual(batch.results[0].sizes, .init(original: original.count, copy: try Data(contentsOf: batch.results[0].url).count))
        XCTAssertLessThan(batch.results[0].sizes.copy, original.count)
    }

    func testCancelDuringCompressionRemovesTheUnfinishedFile() async throws {
        batch.start([try longPDF("long.pdf")])
        await wait { self.isCompressing }
        XCTAssertEqual(try savedNames().count, 1)
        batch.stop()
        XCTAssertEqual(batch.phase, .idle)
        await wait { (try? self.savedNames()) == [] }
        XCTAssertEqual(batch.phase, .idle)
        XCTAssertNil(batch.saveFailure)
    }

    func testCancelAndClearKeepSavedFiles() async throws {
        batch.start([try pdf("a.pdf"), try longPDF("long.pdf")])
        await wait { self.batch.results.count == 1 && self.isCompressing }
        batch.stop()
        await wait { (try? self.savedNames()) == ["a-small.pdf"] }
        XCTAssertEqual(batch.phase, .finished)
        batch.clear()
        XCTAssertTrue(batch.canStart)
        XCTAssertEqual(try savedNames(), ["a-small.pdf"])
    }

    func testCancelRightAfterSkipStaysFinished() async throws {
        let broken = root.appendingPathComponent("broken.pdf")
        try Data("hi".utf8).write(to: broken)
        batch.start([try pdf("a.pdf"), broken, try pdf("b.pdf")])
        await wait { self.batch.phase == .problem(.unreadable) }
        batch.skipFile()
        batch.stop()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(batch.phase, .finished)
        XCTAssertEqual(try savedNames(), ["a-small.pdf"])
    }

    func testStartRemovesFilesLeftByAnInterruptedRun() async throws {
        try Data("half".utf8).write(to: output.appendingPathComponent(".PocketPDF-partial-old"))
        try Data().write(to: output.appendingPathComponent(".other"))
        batch.start([try pdf("a.pdf")])
        await wait { self.batch.phase == .finished }
        XCTAssertEqual(try savedNames(), [".other", "a-small.pdf"])
    }

    func testBadInputsPauseTheBatch() async throws {
        let text = root.appendingPathComponent("notes.txt")
        try Data("hi".utf8).write(to: text)
        let broken = root.appendingPathComponent("broken.pdf")
        try Data("hi".utf8).write(to: broken)
        let missing = root.appendingPathComponent("missing.pdf")
        let locked = root.appendingPathComponent("locked.pdf")
        XCTAssertTrue(PDFDocument(url: try pdf("a.pdf"))!.write(to: locked, withOptions: [.userPasswordOption: "test", .ownerPasswordOption: "test"]))

        batch.start([text, broken, missing, locked])
        await wait { self.batch.phase == .problem(.notPDF) }
        batch.skipFile()
        await wait { self.batch.phase == .problem(.unreadable) }
        batch.skipFile()
        await wait { self.batch.index == 2 && self.batch.phase == .problem(.unreadable) }
        batch.skipFile()
        await wait { self.batch.phase == .problem(.locked) }
        batch.replaceFile(with: try pdf("b.pdf"))
        await wait { self.batch.phase == .finished }
        XCTAssertEqual(try savedNames(), ["b-small.pdf"])
    }

    func testDiscardsACopyThatIsNotSmaller() async throws {
        let input = try write("plain.pdf", pages: 1) { $0.fill(CGRect(x: 10, y: 10, width: 50, height: 50)) }
        batch.start([try pdf("a.pdf"), input], quality: .balanced)
        await wait { if case .problem(.originalSmaller) = self.batch.phase { true } else { false } }
        guard case .problem(.originalSmaller(let sizes)) = batch.phase else { return }
        XCTAssertEqual(sizes.original, try Data(contentsOf: input).count)
        XCTAssertGreaterThanOrEqual(sizes.copy, sizes.original)
        XCTAssertEqual(try savedNames(), ["a-small.pdf"])

        batch.retry(quality: .lowSize)
        XCTAssertEqual(batch.quality, .lowSize)
        await wait { if case .problem(.originalSmaller(let low)) = self.batch.phase { low.copy < sizes.copy } else { false } }
        batch.stop()
        XCTAssertEqual(batch.phase, .finished)
        XCTAssertEqual(batch.results.count, 1)
    }

    func testUnwritableFolderStopsTheBatchAndKeepsEarlierResults() async throws {
        batch.start([try pdf("a.pdf"), try longPDF("b.pdf"), try pdf("c.pdf")])
        await wait { self.batch.results.count == 1 && self.isCompressing }
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: output.path)
        await wait { self.batch.saveFailure != nil }
        XCTAssertEqual(batch.saveFailure, .init(file: "b.pdf", folder: "out"))
        XCTAssertEqual(batch.phase, .finished)
        XCTAssertNotNil(PDFDocument(url: batch.results[0].url))
        XCTAssertEqual(batch.results.count, 1)
    }

    func testCustomQualityUsesTheSliderValues() {
        let defaults = UserDefaults.standard
        let saved = [Quality.customDPIKey, Quality.customJPEGKey].map { ($0, defaults.object(forKey: $0)) }
        defer { for (key, value) in saved { defaults.set(value, forKey: key) } }
        defaults.set(120.0, forKey: Quality.customDPIKey)
        defaults.set(40.0, forKey: Quality.customJPEGKey)
        XCTAssertEqual(Quality.custom.settings, .init(dpi: 120, jpegQuality: 0.4))
    }

    func testUnavailableFolderReportsFailureWithoutStarting() throws {
        batch = Batch(openFolder: { throw CocoaError(.fileNoSuchFile) })
        batch.start([try pdf("a.pdf")])
        XCTAssertEqual(batch.saveFailure?.file, "a.pdf")
        XCTAssertEqual(batch.phase, .idle)
    }

    func testShortensNamesThatLeaveNoRoomForTheSuffix() async throws {
        batch.start([try pdf(String(repeating: "ก", count: 250) + ".pdf")])
        await wait { self.batch.phase == .finished }
        XCTAssertEqual(batch.results.count, 1)
        XCTAssertNil(batch.saveFailure)
    }

    func testResultMovedAwayDoesNotShareItsURLWithALaterResult() async throws {
        let input = try pdf("a.pdf")
        let broken = root.appendingPathComponent("broken.pdf")
        try Data("hi".utf8).write(to: broken)
        batch.start([input, broken, input])
        await wait { self.batch.phase == .problem(.unreadable) }
        try FileManager.default.removeItem(at: batch.results[0].url)
        batch.skipFile()
        await wait { self.batch.phase == .finished }
        XCTAssertEqual(batch.results.map(\.url.lastPathComponent), ["a-small.pdf", "a-small (2).pdf"])
    }

    func testOutputFolderInTheTrashIsUnavailable() throws {
        let defaults = UserDefaults.standard
        let saved = [OutputFolder.bookmarkKey, OutputFolder.nameKey].map { ($0, defaults.object(forKey: $0)) }
        defer { for (key, value) in saved { defaults.set(value, forKey: key) } }

        try OutputFolder.save(output)
        let opened = try OutputFolder.open()
        opened.stopAccessingSecurityScopedResource()
        XCTAssertEqual(opened.lastPathComponent, "out")

        let trash = root.appendingPathComponent(".Trash")
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        let trashed = trash.appendingPathComponent("out")
        try FileManager.default.moveItem(at: output, to: trashed)
        XCTAssertThrowsError(try OutputFolder.open())
    }

    private var isCompressing: Bool {
        if case .compressing = batch.phase { true } else { false }
    }

    /// Starts with a page of random pixels, which take far more space than their JPEG copy.
    private func pdf(_ name: String, pages: Int = 1) throws -> URL {
        let (width, height) = (600, 300)
        let pixels = Data((0..<width * height * 4).map { _ in UInt8.random(in: 0...255) })
        let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                            provider: CGDataProvider(data: pixels as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        var isFirstPage = true
        return try write(name, pages: pages) { context in
            if isFirstPage { context.draw(image, in: CGRect(x: 0, y: 0, width: 200, height: 100)) }
            isFirstPage = false
        }
    }

    /// Takes long enough to compress for a test to step in.
    private func longPDF(_ name: String) throws -> URL { try pdf(name, pages: 300) }

    private func write(_ name: String, pages: Int, draw: (CGContext) -> Void) throws -> URL {
        let url = root.appendingPathComponent(name)
        var box = CGRect(x: 0, y: 0, width: 200, height: 100)
        let context = try XCTUnwrap(CGContext(url as CFURL, mediaBox: &box, nil))
        for _ in 0..<pages {
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
        }
        context.closePDF()
        return url
    }

    private func savedNames() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: output.path).sorted()
    }

    private func wait(line: UInt = #line, until condition: () -> Bool) async {
        for _ in 0..<500 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(condition(), line: line)
    }
}
