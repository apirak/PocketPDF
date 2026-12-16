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
        batch = makeBatch()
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
        XCTAssertEqual(batch.results.map(\.lastPathComponent), ["a-sample.pdf", "a-sample (2).pdf"])
        XCTAssertTrue(batch.results.allSatisfy { PDFDocument(url: $0) != nil })
        XCTAssertEqual(try Data(contentsOf: input), original)
    }

    func testCancelBeforeFirstResultReturnsToStart() async throws {
        batch.start([try pdf("a.pdf")])
        batch.stop()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(batch.phase, .idle)
        XCTAssertEqual(try savedNames(), [])
    }

    func testCancelAndClearKeepSavedFiles() async throws {
        batch = makeBatch(stepDuration: .milliseconds(20))
        batch.start([try pdf("a.pdf"), try pdf("b.pdf")])
        await wait { self.batch.results.count == 1 }
        batch.stop()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(batch.phase, .finished)
        XCTAssertEqual(try savedNames(), ["a-sample.pdf"])
        batch.clear()
        XCTAssertTrue(batch.canStart)
        XCTAssertEqual(try savedNames(), ["a-sample.pdf"])
    }

    func testBadInputsPauseTheBatch() async throws {
        let text = root.appendingPathComponent("notes.txt")
        try Data("hi".utf8).write(to: text)
        let broken = root.appendingPathComponent("broken.pdf")
        try Data("hi".utf8).write(to: broken)
        let locked = root.appendingPathComponent("locked.pdf")
        XCTAssertTrue(PDFDocument(url: try pdf("a.pdf"))!.write(to: locked, withOptions: [.userPasswordOption: "test", .ownerPasswordOption: "test"]))

        batch.start([text, broken, locked])
        await wait { self.batch.phase == .problem(.notPDF) }
        batch.skipFile()
        await wait { self.batch.phase == .problem(.unreadable) }
        batch.skipFile()
        await wait { self.batch.phase == .problem(.locked) }
        batch.replaceFile(with: try pdf("b.pdf"))
        await wait { self.batch.phase == .finished }
        XCTAssertEqual(try savedNames(), ["b-sample.pdf"])
    }

    func testSimulatedProblemCanBeRetried() async throws {
        batch.simulatedError = .originalSmaller
        batch.start([try pdf("a.pdf"), try pdf("b.pdf")])
        await wait { self.batch.phase == .problem(.originalSmaller) }
        XCTAssertEqual(batch.results.count, 1)
        batch.retry(quality: .lowSize)
        XCTAssertEqual(batch.quality, .lowSize)
        await wait { self.batch.phase == .finished }
        XCTAssertEqual(batch.results.count, 2)
    }

    func testUnwritableFolderStopsTheBatchAndKeepsEarlierResults() async throws {
        batch = makeBatch(stepDuration: .milliseconds(20))
        batch.start([try pdf("a.pdf"), try pdf("b.pdf"), try pdf("c.pdf")])
        await wait { self.batch.results.count == 1 }
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: output.path)
        await wait { self.batch.saveFailure != nil }
        XCTAssertEqual(batch.saveFailure, .init(file: "b.pdf", folder: "out"))
        XCTAssertEqual(batch.phase, .finished)
        XCTAssertNotNil(PDFDocument(url: batch.results[0]))
        XCTAssertEqual(batch.results.count, 1)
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
        batch = makeBatch(stepDuration: .milliseconds(20))
        let input = try pdf("a.pdf")
        batch.start([input, input])
        await wait { self.batch.results.count == 1 }
        try FileManager.default.removeItem(at: batch.results[0])
        await wait { self.batch.phase == .finished }
        XCTAssertEqual(batch.results.map(\.lastPathComponent), ["a-sample.pdf", "a-sample (2).pdf"])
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

    private func makeBatch(stepDuration: Duration = .milliseconds(1)) -> Batch {
        Batch(openFolder: { [output] in output! }, stepDuration: stepDuration)
    }

    private func pdf(_ name: String) throws -> URL {
        let url = root.appendingPathComponent(name)
        try FileManager.default.copyItem(at: Bundle.main.url(forResource: "PocketPDF-Sample", withExtension: "pdf")!, to: url)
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
