import CoreGraphics
import CoreText
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

/// Rebuilds a PDF from one JPEG image per page, with the text PDFKit can read placed invisibly over it line by line, so the copy stays searchable
/// unless the PDF's owner disallowed copying.
/// Links, forms and annotations aren't kept.
nonisolated enum Compressor {
    /// The blueprint's 16 MP limit in binary units, so a 1920 × 1080 pt slide still fits at 200 DPI.
    private static let maxPixels = 16.0 * 1024 * 1024
    /// The JPEG encoder fails on longer sides.
    private static let maxSide = 65_500.0

    /// Writes the compressed copy to `output`, which is incomplete if this throws. Closes `output` and returns the page count.
    /// - Parameter progress: Receives the finished and total page counts, at most ten times a second.
    @discardableResult
    @concurrent static func compress(
        _ file: URL, to output: FileHandle, settings: Quality.Settings,
        firstPageJPEG: (@MainActor (Data) -> Void)? = nil,
        progress: @MainActor (Int, Int) -> Void = { _, _ in }
    ) async throws -> Int {
        defer { try? output.close() }
        let document = try open(file)
        let pageCount = document.numberOfPages
        // Core Graphics can't read a page's text, so PDFKit opens the file a second time. Text the PDF's owner protected from copying stays out.
        // shortcut: PDFKit keeps each page's text layout until the document is released, tens of kilobytes a page. Reopen it every few hundred pages if long files run out of memory.
        let text = PDFDocument(url: file).flatMap { $0.allowsCopying && $0.pageCount == pageCount ? $0 : nil }
        await progress(0, pageCount)

        let writer = Writer(output)
        guard let consumer = writer.makeConsumer(), let pdf = CGContext(consumer: consumer, mediaBox: nil, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        var isClosed = false
        defer { if !isClosed { pdf.closePDF() } }
        var lastUpdate = ContinuousClock.now
        for number in 1...pageCount {
            try Task.checkCancellation()
            let jpeg = try autoreleasepool {
                guard let page = document.page(at: number) else { throw Batch.Problem.unreadable }
                return try appendJPEGPage(page, text: text?.page(at: number - 1), to: pdf, settings: settings)
            }
            if let error = writer.error { throw error }
            if number == 1, let firstPageJPEG { await firstPageJPEG(jpeg as Data) }
            if number == pageCount || lastUpdate.duration(to: .now) >= .milliseconds(100) {
                lastUpdate = .now
                await progress(number, pageCount)
            }
        }
        pdf.closePDF()
        isClosed = true
        if let error = writer.error { throw error }
        return pageCount
    }

    private static func open(_ file: URL) throws -> CGPDFDocument {
        let type = try? file.resourceValues(forKeys: [.contentTypeKey]).contentType
        if let type, !type.conforms(to: .pdf) { throw Batch.Problem.notPDF }
        guard let document = CGPDFDocument(file as CFURL) else { throw Batch.Problem.unreadable }
        guard document.isUnlocked else { throw Batch.Problem.locked }
        guard document.numberOfPages > 0 else { throw Batch.Problem.unreadable }
        return document
    }

    /// Appends the compressed page and returns the JPEG that was embedded in it.
    private static func appendJPEGPage(_ page: CGPDFPage, text: PDFPage?, to pdf: CGContext, settings: Quality.Settings) throws -> NSMutableData {
        // Viewers limit the crop box to the media box. Core Graphics reports it as the file has it.
        let whole = page.getBoxRect(.cropBox), limited = whole.intersection(page.getBoxRect(.mediaBox))
        let crop = limited.isEmpty ? whole : limited
        let isSideways = page.rotationAngle % 180 != 0
        var box = CGRect(x: 0, y: 0, width: isSideways ? crop.height : crop.width, height: isSideways ? crop.width : crop.height)
        let width = (box.width * settings.dpi / 72).rounded(.up)
        let height = (box.height * settings.dpi / 72).rounded(.up)
        guard width > 0, height > 0 else { throw Batch.Problem.unreadable }
        guard width * height <= maxPixels, max(width, height) <= maxSide else { throw Batch.Problem.pageTooLarge }

        guard let bitmap = CGContext(
            data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { throw Batch.Problem.unreadable }
        bitmap.setFillColor(CGColor(gray: 1, alpha: 1))
        bitmap.fill(CGRect(x: 0, y: 0, width: width, height: height))
        // getDrawingTransform never enlarges a page, so scale points to pixels first.
        bitmap.scaleBy(x: width / box.width, y: height / box.height)
        let transform = page.getDrawingTransform(.cropBox, rect: box, rotate: 0, preserveAspectRatio: true)
        bitmap.concatenate(transform)
        bitmap.drawPDFPage(page)

        let jpeg = NSMutableData()
        guard let image = bitmap.makeImage(),
              let encoder = CGImageDestinationCreateWithData(jpeg, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw Batch.Problem.unreadable }
        CGImageDestinationAddImage(encoder, image, [kCGImageDestinationLossyCompressionQuality: settings.jpegQuality] as CFDictionary)
        // An image made straight from JPEG data goes into the PDF without being encoded again.
        guard CGImageDestinationFinalize(encoder), let provider = CGDataProvider(data: jpeg),
              let encoded = CGImage(jpegDataProviderSource: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { throw Batch.Problem.unreadable }

        // shortcut: Quartz keeps every page's JPEG until the PDF closes, so memory grows by about the size of the copy. Write the PDF objects directly if copies reach hundreds of megabytes.
        pdf.beginPage(mediaBox: &box)
        pdf.draw(encoded, in: box)
        if let text { drawInvisibleText(of: text, in: crop, to: pdf, transform: transform) }
        pdf.endPage()
        return jpeg
    }

    /// Draws each line of the page's text inside the crop box, stretched to the box it has in the original.
    private static func drawInvisibleText(of page: PDFPage, in crop: CGRect, to pdf: CGContext, transform: CGAffineTransform) {
        // shortcut: a line is one box, so a word in mid-line can be found a few points off, and sloped or vertical lines are misplaced. Place words or glyphs if highlights must be exact.
        guard let lines = page.selection(for: crop)?.selectionsByLine() else { return }
        // Core Text substitutes another font for characters Helvetica lacks, such as Thai.
        let font = CTFontCreateWithName("Helvetica" as CFString, 12, nil)
        pdf.saveGState()
        defer { pdf.restoreGState() }
        pdf.concatenate(transform)
        pdf.setTextDrawingMode(.invisible)
        for selection in lines {
            let bounds = selection.bounds(for: page)
            guard let string = selection.string?.trimmingCharacters(in: .whitespacesAndNewlines), !string.isEmpty else { continue }
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: [.font: font]))
            var ascent: CGFloat = 0, descent: CGFloat = 0
            let width = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
            guard width > 0, ascent + descent > 0, bounds.width > 0, bounds.height > 0 else { continue }
            pdf.saveGState()
            pdf.translateBy(x: bounds.minX, y: bounds.minY)
            pdf.scaleBy(x: bounds.width / width, y: bounds.height / (ascent + descent))
            pdf.textPosition = CGPoint(x: 0, y: descent)
            // Emoji are images, which the text mode doesn't hide and the PDF would store, so they're left out.
            for run in CTLineGetGlyphRuns(line) as! [CTRun] {
                let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
                if !CTFontGetSymbolicTraits(font).contains(.traitColorGlyphs) { CTRunDraw(run, pdf, CFRange()) }
            }
            pdf.restoreGState()
        }
    }

    /// Sends PDF data to a file and keeps the first write error, which a URL-based PDF context would hide.
    private final class Writer {
        private let output: FileHandle
        private(set) var error: Error?

        init(_ output: FileHandle) { self.output = output }

        func makeConsumer() -> CGDataConsumer? {
            var callbacks = CGDataConsumerCallbacks(
                putBytes: { info, bytes, count in
                    Unmanaged<Writer>.fromOpaque(info!).takeUnretainedValue().write(UnsafeRawBufferPointer(start: bytes, count: count))
                },
                releaseConsumer: { Unmanaged<Writer>.fromOpaque($0!).release() }
            )
            return CGDataConsumer(info: Unmanaged.passRetained(self).toOpaque(), cbks: &callbacks)
        }

        private func write(_ bytes: UnsafeRawBufferPointer) -> Int {
            guard error == nil else { return 0 }
            do {
                try output.write(contentsOf: bytes)
                return bytes.count
            } catch {
                self.error = error
                return 0
            }
        }
    }
}
