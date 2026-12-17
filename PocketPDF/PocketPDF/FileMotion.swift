import SwiftUI
import UniformTypeIdentifiers

struct PDFPreviewImage: View {
    static let resultSize: CGFloat = 56
    static let statusSize: CGFloat = 32
    private static let pdfIcon = NSWorkspace.shared.icon(for: .pdf)

    var image: CGImage? = nil
    let size: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1).resizable()
            } else {
                Image(nsImage: Self.pdfIcon).resizable()
            }
        }
        .aspectRatio(contentMode: .fit)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct ResultLocations: PreferenceKey {
    var viewport: Anchor<CGRect>?
    var icons: [URL: Anchor<CGRect>] = [:]

    static var defaultValue: Self { Self() }

    static func reduce(value: inout Self, nextValue: () -> Self) {
        let next = nextValue()
        value.viewport = next.viewport ?? value.viewport
        value.icons.merge(next.icons) { _, new in new }
    }
}

struct FileMotion: Identifiable {
    static let easing = UnitCurve.bezier(
        startControlPoint: UnitPoint(x: 0.32, y: 0.72),
        endControlPoint: UnitPoint(x: 0, y: 1)
    )

    let id = UUID()
    let origin: CGPoint
    var started = Date.now
    let duration: TimeInterval

    var end: Date { started.addingTimeInterval(duration) }
    var remaining: Duration { .seconds(max(0, end.timeIntervalSinceNow)) }

    func position(at date: Date, toward destination: CGPoint) -> CGPoint {
        let progress = Self.easing.value(at: min(1, max(0, date.timeIntervalSince(started) / duration)))
        return CGPoint(
            x: origin.x + (destination.x - origin.x) * progress,
            y: origin.y + (destination.y - origin.y) * progress
        )
    }
}

struct FlyingPDF: View {
    let motion: FileMotion
    let destination: CGPoint?
    let size: CGFloat
    var image: CGImage? = nil
    var hasLanded = false
    let onLanding: () -> Void

    var body: some View {
        TimelineView(.animation(paused: hasLanded)) { timeline in
            if let destination, !hasLanded, timeline.date >= motion.started {
                PDFPreviewImage(image: image, size: size)
                    .position(motion.position(at: timeline.date, toward: destination))
            }
        }
        .onChange(of: destination != nil) { wasVisible, isVisible in
            if wasVisible, !isVisible, !hasLanded { onLanding() }
        }
        .task(id: motion.id) {
            do {
                try await Task.sleep(for: motion.remaining)
            } catch {
                return
            }
            onLanding()
        }
    }
}
