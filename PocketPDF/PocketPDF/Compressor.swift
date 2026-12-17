import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Rebuilds a PDF from one JPEG image per page. Text, links, forms and annotations aren't kept.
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
                return try appendJPEGPage(page, to: pdf, settings: settings)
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
    private static func appendJPEGPage(_ page: CGPDFPage, to pdf: CGContext, settings: Quality.Settings) throws -> NSMutableData {
        let crop = page.getBoxRect(.cropBox)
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
        bitmap.concatenate(page.getDrawingTransform(.cropBox, rect: box, rotate: 0, preserveAspectRatio: true))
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
        pdf.endPage()
        return jpeg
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
