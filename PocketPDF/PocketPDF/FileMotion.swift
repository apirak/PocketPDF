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
                Image(decorative: image, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .shadow(color: .black.opacity(0.28), radius: 2, x: 0, y: 1)
            } else {
                Image(nsImage: Self.pdfIcon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
        }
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
    var timeUntilStart: Duration { .seconds(max(0, started.timeIntervalSinceNow)) }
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
    var preview: ResultPreview? = nil
    var hasLanded = false
    let onLanding: (CGImage?) -> Void
    @State private var flightImage: CGImage?
    @State private var hasStarted = false

    var body: some View {
        TimelineView(.animation(paused: !hasStarted || hasLanded)) { timeline in
            if let destination, hasStarted, !hasLanded {
                PDFPreviewImage(image: flightImage, size: size)
                    .position(motion.position(at: timeline.date, toward: destination))
            }
        }
        .onChange(of: destination != nil, initial: true) { _, isVisible in
            if !isVisible, !hasLanded {
                onLanding(hasStarted ? flightImage : preview?.image)
            }
        }
        .task(id: motion.id) {
            do {
                try await Task.sleep(for: motion.timeUntilStart)
                guard !hasLanded else { return }
                flightImage = preview?.image
                hasStarted = true
                try await Task.sleep(for: motion.remaining)
                if !hasLanded { onLanding(flightImage) }
            } catch {
                return
            }
        }
    }
}
