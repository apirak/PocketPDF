import Combine
import Foundation
import ImageIO

/// A small thumbnail of the first JPEG page embedded in the compressed PDF.
final class ResultPreview: ObservableObject {
    @Published private(set) var image: CGImage?

    func load(_ jpeg: Data) {
        Task(priority: .utility) { [weak self] in
            let image = await Self.thumbnail(of: jpeg)
            self?.image = image
        }
    }

    @concurrent private static func thumbnail(of jpeg: Data) async -> CGImage? {
        guard let source = CGImageSourceCreateWithData(jpeg as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 112,
            kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary)
    }
}
