import ImageIO
import PDFKit
import XCTest
@testable import PocketPDF

@MainActor final class CompressorTests: XCTestCase {
    private var root: URL!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try FileManager.default.removeItem(at: root)
    }

    func testOnePagePDFCanBeOpened() async throws {
        let output = try await compress(try makePDF([Page()]))
        XCTAssertEqual(CGPDFDocument(output as CFURL)?.numberOfPages, 1)
    }

    func testKeepsPageCountSizeCropAndRotationAsSeen() async throws {
        let full = CGRect(x: 0, y: 0, width: 200, height: 100)
        let input = try makePDF([
            Page(),
            Page(media: CGRect(x: -20, y: 30, width: 300, height: 160)),
            Page(crop: CGRect(x: 20, y: 10, width: 120, height: 70)),
            Page(crop: CGRect(x: 20, y: 10, width: 120, height: 70), rotation: 90),
            Page(rotation: 180),
            Page(rotation: 270),
            Page(rotation: -90),
            // Viewers limit the crop box to the media box.
            Page(media: full, crop: CGRect(x: 100, y: -50, width: 200, height: 120), rotation: 90),
        ])
        let before = try Data(contentsOf: input)
        let output = try await compress(input, dpi: 144)

        let original = try XCTUnwrap(PDFDocument(url: input)), copy = try XCTUnwrap(PDFDocument(url: output))
        XCTAssertEqual(copy.pageCount, original.pageCount)
        for index in 0..<original.pageCount {
            let (a, b) = (original.page(at: index)!, copy.page(at: index)!)
            XCTAssertEqual(visibleSize(b), visibleSize(a), "page \(index + 1)")
            XCTAssertLessThan(difference(a, b), 0.03, "page \(index + 1)")
        }
        XCTAssertEqual(try Data(contentsOf: input), before)
    }

    func testKeepsTextSearchableWhereItWas() async throws {
        let crop = CGRect(x: 20, y: 10, width: 120, height: 70)
        let input = try makePDF([
            Page(text: text),
            Page(media: CGRect(x: -20, y: 30, width: 300, height: 160), text: text + "\nบรรทัดที่สอง line two"),
            Page(crop: crop, text: text),
            Page(crop: crop, rotation: 90, text: text),
            Page(rotation: 270, text: text),
        ])
        let output = try await compress(input, dpi: 144)

        let original = try XCTUnwrap(PDFDocument(url: input)), copy = try XCTUnwrap(PDFDocument(url: output))
        for index in 0..<original.pageCount {
            let (a, b) = (original.page(at: index)!, copy.page(at: index)!)
            let lines = try XCTUnwrap(a.string?.trimmingCharacters(in: .whitespacesAndNewlines))
            XCTAssertTrue(lines.contains("น้ำผึ้ง"), "page \(index + 1)")
            XCTAssertEqual(b.string?.trimmingCharacters(in: .whitespacesAndNewlines), lines, "page \(index + 1)")
            // A whole line is placed as one box, so only the line's position is exact.
            for (word, accuracy) in lines.split(separator: "\n").map({ (String($0), 1.0) }) + [("Pocket", 6), ("น้ำผึ้ง", 6)] {
                let (expected, found) = (seen(word, on: a), seen(word, on: b))
                XCTAssertEqual(expected.count, 1, "\(word) on original page \(index + 1)")
                XCTAssertEqual(found.count, 1, "\(word) on page \(index + 1)")
                guard let expected = expected.first, let found = found.first else { continue }
                for (x, y) in [(found.minX, expected.minX), (found.minY, expected.minY), (found.maxX, expected.maxX), (found.maxY, expected.maxY)] {
                    XCTAssertEqual(x, y, accuracy: accuracy, "\(word) on page \(index + 1)")
                }
            }
        }
    }

    func testTextLayerIsInvisibleAndThePageStaysOneJPEG() async throws {
        let blank = try await compress(try makePDF([Page()]))
        let plain = pixels(try XCTUnwrap(PDFDocument(url: blank)?.page(at: 0)))
        // An emoji is an image, which invisible text mode alone doesn't hide. It's left out of the text.
        for (sample, words) in [(text, [text]), ("Hi 😀 there", ["Hi", "there"])] {
            var jpeg = Data()
            let output = try await compress(try makePDF([Page(text: sample)]), firstPageJPEG: { jpeg = $0 })
            let page = try XCTUnwrap(PDFDocument(url: output)?.page(at: 0))
            for word in words { XCTAssertEqual(page.string?.contains(word), true, word) }
            // The page's only image is the JPEG as it was encoded.
            XCTAssertEqual(images(output), [jpeg], sample)
            // The page shows what a page holding only its JPEG shows.
            let only = try makeJPEGPage(jpeg)
            XCTAssertTrue(pixels(page) == pixels(only), sample)
            if sample == text { XCTAssertTrue(pixels(page) == plain) }
        }
    }

    func testTextProtectedFromCopyingIsLeftOut() async throws {
        let input = root.appendingPathComponent("protected.pdf")
        var media = CGRect(x: 0, y: 0, width: 200, height: 100)
        let options = [kCGPDFContextOwnerPassword: "owner", kCGPDFContextAllowsCopying: false] as CFDictionary
        let context = try XCTUnwrap(CGContext(input as CFURL, mediaBox: &media, options))
        context.beginPDFPage(nil)
        context.textPosition = CGPoint(x: 30, y: 38)
        CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: "Pocket")), context)
        context.endPDFPage()
        context.closePDF()
        let original = try XCTUnwrap(PDFDocument(url: input))
        XCTAssertEqual(original.allowsCopying, false)
        XCTAssertEqual(original.string?.contains("Pocket"), true)

        let output = try await compress(input)
        let copy = try XCTUnwrap(PDFDocument(url: output))
        XCTAssertEqual(copy.pageCount, 1)
        XCTAssertEqual(copy.string ?? "", "")
    }

    func testResolutionAndJPEGQualityControlTheImage() async throws {
        let input = try makePDF([Page()])
        let low = try await compress(input, dpi: 72, jpegQuality: 0.3)
        let lowSize = try Data(contentsOf: low).count
        XCTAssertEqual(imageWidth(low), 200)
        let high = try await compress(input, dpi: 200, jpegQuality: 0.95)
        XCTAssertEqual(imageWidth(high), 556)
        XCTAssertGreaterThan(try Data(contentsOf: high).count, lowSize)
    }

    func testReportsTheFirstCompressedPageOnceForThePreview() async throws {
        let input = try makePDF([Page(rotation: 90), Page()])
        let output = root.appendingPathComponent("preview.pdf")
        try Data().write(to: output)

        var pages: [Data] = []
        try await Compressor.compress(
            input, to: FileHandle(forWritingTo: output), settings: .init(dpi: 72, jpegQuality: 0.75),
            firstPageJPEG: { pages.append($0) }
        )

        XCTAssertEqual(pages.count, 1)
        let data = try XCTUnwrap(pages.first)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, 100)
        XCTAssertEqual(image.height, 200)
        XCTAssertEqual(CGPDFDocument(output as CFURL)?.numberOfPages, 2)
    }

    func testPageOverThePixelLimitIsReported() async throws {
        let slide = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        _ = try await compress(try makePDF([Page(media: slide)]), dpi: 200)
        await assertProblem(.pageTooLarge, try makePDF([Page(media: slide)]), dpi: 240)
        // Few pixels overall, but a side the JPEG encoder can't handle.
        await assertProblem(.pageTooLarge, try makePDF([Page(media: CGRect(x: 0, y: 0, width: 10, height: 40_000))]), dpi: 144)
    }

    func testReportsWriteFailure() async throws {
        let input = try makePDF([Page()])
        do {
            // Writing to a handle opened for reading fails the way a full disk does: after the engine has started.
            try await Compressor.compress(input, to: FileHandle(forReadingFrom: input), settings: Quality.balanced.settings)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual((error as NSError).domain, NSCocoaErrorDomain)
        }
    }

    private struct Page {
        var media = CGRect(x: 0, y: 0, width: 200, height: 100)
        var crop: CGRect?
        var rotation = 0
        var text: String?
    }

    /// Thai with stacked vowels and tone marks.
    private let text = "Pocket ที่นี่มีน้ำผึ้ง"

    /// Where PDFKit finds `word` on the page as displayed, after its crop and rotation.
    private func seen(_ word: String, on page: PDFPage) -> [CGRect] {
        (page.document?.findString(word, withOptions: []) ?? []).filter { $0.pages.first == page }
            .map { $0.bounds(for: page).applying(page.transform(for: .cropBox)) }
    }

    private func compress(
        _ input: URL, dpi: Double = 72, jpegQuality: Double = 0.75, firstPageJPEG: (@MainActor (Data) -> Void)? = nil
    ) async throws -> URL {
        let output = root.appendingPathComponent("out.pdf")
        try Data().write(to: output)
        try await Compressor.compress(
            input, to: FileHandle(forWritingTo: output), settings: .init(dpi: dpi, jpegQuality: jpegQuality), firstPageJPEG: firstPageJPEG
        )
        return output
    }

    /// A 200 × 100 pt page that holds only the image.
    private func makeJPEGPage(_ jpeg: Data) throws -> PDFPage {
        let data = NSMutableData()
        var media = CGRect(x: 0, y: 0, width: 200, height: 100)
        let context = try XCTUnwrap(CGContext(consumer: CGDataConsumer(data: data)!, mediaBox: &media, nil))
        let image = try XCTUnwrap(CGImage(jpegDataProviderSource: CGDataProvider(data: jpeg as CFData)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent))
        context.beginPDFPage(nil)
        context.draw(image, in: media)
        context.endPDFPage()
        context.closePDF()
        return try XCTUnwrap(PDFDocument(data: data as Data)?.page(at: 0))
    }

    private func assertProblem(_ expected: Batch.Problem, _ input: URL, dpi: Double, line: UInt = #line) async {
        do {
            _ = try await compress(input, dpi: dpi)
            XCTFail("Expected \(expected)", line: line)
        } catch {
            XCTAssertEqual(error as? Batch.Problem, expected, line: line)
        }
    }

    /// Each page has a different color in each corner area, so a wrong crop or rotation shows.
    private func makePDF(_ pages: [Page]) throws -> URL {
        let url = root.appendingPathComponent("in.pdf")
        let data = NSMutableData()
        let context = try XCTUnwrap(CGContext(consumer: CGDataConsumer(data: data)!, mediaBox: nil, nil))
        for page in pages {
            var media = page.media
            context.beginPDFPage([kCGPDFContextMediaBox: Data(bytes: &media, count: MemoryLayout<CGRect>.size)] as CFDictionary)
            for (column, row, color) in [(0, 0, NSColor.red), (1, 0, .green), (0, 1, .blue), (1, 1, .orange)] {
                context.setFillColor(color.cgColor)
                context.fill(CGRect(x: media.minX + CGFloat(column) * media.width / 2, y: media.minY + CGFloat(row) * media.height / 2,
                                    width: media.width / 3, height: media.height / 3))
            }
            if let text = page.text {
                // White on the white band between the squares, so the page looks the same with and without text.
                let attributes: [NSAttributedString.Key: Any] = [
                    .font: CTFontCreateWithName("Thonburi" as CFString, 8, nil), .init(kCTForegroundColorFromContextAttributeName as String): true,
                ]
                context.setFillColor(.white)
                let lines = text.split(separator: "\n")
                for (row, line) in lines.enumerated() {
                    context.textPosition = CGPoint(x: media.minX + 30, y: media.minY + media.height * 0.38 + CGFloat(lines.count - 1 - row) * 10)
                    CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: String(line), attributes: attributes)), context)
                }
            }
            context.endPDFPage()
        }
        context.closePDF()
        // Pages are changed in place: PDFKit garbles Thai text on pages it copies into another document.
        let document = try XCTUnwrap(PDFDocument(data: data as Data))
        for (index, page) in pages.enumerated() {
            let copy = try XCTUnwrap(document.page(at: index))
            if let crop = page.crop { copy.setBounds(crop, for: .cropBox) }
            copy.rotation = page.rotation
        }
        XCTAssertTrue(document.write(to: url))
        return url
    }

    private func visibleSize(_ page: PDFPage) -> CGSize {
        let size = page.bounds(for: .cropBox).size
        return page.rotation % 180 == 0 ? size : CGSize(width: size.height, height: size.width)
    }

    /// Average difference per color channel, from 0 to 1, between two pages as PDFKit shows them.
    private func difference(_ a: PDFPage, _ b: PDFPage) -> Double {
        let (x, y) = (pixels(a), pixels(b))
        guard x.count == y.count else { return 1 }
        return zip(x, y).reduce(0) { $0 + abs(Double($1.0) - Double($1.1)) } / Double(x.count) / 255
    }

    private func pixels(_ page: PDFPage) -> [UInt8] {
        let size = visibleSize(page)
        let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: Int(size.width) * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        context.setFillColor(.white)
        context.fill(CGRect(origin: .zero, size: size))
        page.draw(with: .cropBox, to: context)
        return Array(UnsafeRawBufferPointer(start: context.data!, count: Int(size.width) * 4 * Int(size.height)))
    }

    /// The stored bytes of every image on the first page.
    private func images(_ url: URL) -> [Data] {
        var resources: CGPDFDictionaryRef?, objects: CGPDFDictionaryRef?
        guard let page = CGPDFDocument(url as CFURL)?.page(at: 1), let dictionary = page.dictionary,
              CGPDFDictionaryGetDictionary(dictionary, "Resources", &resources),
              CGPDFDictionaryGetDictionary(resources!, "XObject", &objects) else { return [] }
        var images: [Data] = []
        CGPDFDictionaryApplyBlock(objects!, { _, object, _ in
            var stream: CGPDFStreamRef?
            var format = CGPDFDataFormat.raw
            if CGPDFObjectGetValue(object, .stream, &stream), let data = CGPDFStreamCopyData(stream!, &format) { images.append(data as Data) }
            return true
        }, nil)
        return images
    }

    /// The pixel width of the first page's only image, which must still be a JPEG.
    private func imageWidth(_ url: URL) -> Int? {
        var resources: CGPDFDictionaryRef?, objects: CGPDFDictionaryRef?
        guard let page = CGPDFDocument(url as CFURL)?.page(at: 1), let dictionary = page.dictionary,
              CGPDFDictionaryGetDictionary(dictionary, "Resources", &resources),
              CGPDFDictionaryGetDictionary(resources!, "XObject", &objects) else { return nil }
        var width: CGPDFInteger = 0
        CGPDFDictionaryApplyBlock(objects!, { _, object, _ in
            var stream: CGPDFStreamRef?
            var format = CGPDFDataFormat.raw
            guard CGPDFObjectGetValue(object, .stream, &stream), CGPDFStreamCopyData(stream!, &format) != nil, format == .jpegEncoded else { return true }
            CGPDFDictionaryGetInteger(CGPDFStreamGetDictionary(stream!)!, "Width", &width)
            return true
        }, nil)
        return width
    }
}
