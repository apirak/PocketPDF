import SwiftUI

/// The moving background of the card. To change the background, replace this view.
/// Its shader is in CardBackground.metal.
struct CardBackground: View {
    let phase: Batch.Phase
    @State private var clock = TunnelClock()
    /// The tunnel has stopped, so nothing needs to be drawn again.
    @State private var hasStopped = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            TimelineView(.animation(paused: reduceMotion || !appearsActive || hasStopped)) { timeline in
                let size = geometry.size
                let frame = clock.advance(to: timeline.date, speed: speed, pointer: pointer(in: size))
                Rectangle().colorEffect(ShaderLibrary.lightTunnel(
                    .float2(size),
                    .float(frame.time),
                    .float(frame.drift),
                    .float2(frame.steer),
                    .color(Color(nsColor: .systemTeal)),
                    .color(Color(nsColor: .systemMint)),
                    .float(colorScheme == .light ? 1 : 0)
                ))
            }
        }
        .opacity(phase == .idle ? 1 : 0.35)
        .animation(.easeInOut(duration: 0.4), value: phase == .idle)
        .task(id: speed) {
            hasStopped = false
            guard speed == 0 else { return }
            // Long enough for the clock to ease to a stop.
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            hasStopped = true
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The tunnel nearly stops while files are processed, and stops behind the results.
    private var speed: Double {
        switch phase {
        case .idle: 1
        case .checking, .compressing, .problem: 0.15
        case .finished: 0
        }
    }

    /// The pointer's offset from the center, where 1 is half the card's shorter side. The card fills the window.
    private func pointer(in size: CGSize) -> CGPoint? {
        guard let window = NSApp.keyWindow else { return nil }
        let mouse = window.mouseLocationOutsideOfEventStream
        // Window coordinates start at the bottom left.
        let point = CGPoint(x: mouse.x, y: size.height - mouse.y)
        guard CGRect(origin: .zero, size: size).contains(point) else { return nil }
        let scale = max(1, min(size.width, size.height) / 2)
        return CGPoint(x: (point.x - size.width / 2) / scale, y: (point.y - size.height / 2) / scale)
    }
}

/// Keeps the tunnel's time, and eases it toward each new speed.
final class TunnelClock {
    struct Frame: Equatable {
        var time = 0.0
        var drift = 0.0
        var steer = CGPoint.zero
    }

    private(set) var frame = Frame()
    private var last: Date?
    private var rate = 1.0

    func advance(to date: Date, speed: Double, pointer: CGPoint?) -> Frame {
        // A pause must not show as a jump.
        let step = last.map { min(max(date.timeIntervalSince($0), 0), 0.05) } ?? 0
        last = date
        rate += (speed - rate) * (1 - exp(-step / 0.8))
        frame.time += step * 0.1 * rate
        frame.drift += step * 0.3 * rate
        // The tunnel leans toward the pointer and eases back when it leaves.
        let follow = 1 - exp(-step / 0.6)
        frame.steer.x += ((pointer?.x ?? 0) * 0.25 - frame.steer.x) * follow
        frame.steer.y += ((pointer?.y ?? 0) * 0.25 - frame.steer.y) * follow
        return frame
    }
}
