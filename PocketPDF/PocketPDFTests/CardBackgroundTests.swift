import XCTest
@testable import PocketPDF

@MainActor final class CardBackgroundTests: XCTestCase {
    func testClockEasesToAStopAndBackAndIgnoresAPause() {
        let clock = TunnelClock()
        var date = Date(timeIntervalSinceReferenceDate: 0)
        func run(seconds: Int, speed: Double) -> Double {
            for _ in 0..<(seconds * 60) {
                date += 1.0 / 60
                _ = clock.advance(to: date, speed: speed, pointer: nil)
            }
            return clock.frame.time
        }
        _ = clock.advance(to: date, speed: 1, pointer: nil)
        XCTAssertEqual(run(seconds: 1, speed: 1), 0.1, accuracy: 1e-6)

        // Still moving just after the speed drops, and stopped five seconds later.
        let slowing = run(seconds: 1, speed: 0)
        XCTAssertGreaterThan(slowing, 0.11)
        let stopped = run(seconds: 5, speed: 0)
        XCTAssertEqual(run(seconds: 1, speed: 0), stopped, accuracy: 1e-4)

        let resumed = run(seconds: 6, speed: 1)
        XCTAssertEqual(run(seconds: 1, speed: 1) - resumed, 0.1, accuracy: 1e-3)

        // An hour's pause counts as one frame.
        date += 3600
        let before = clock.frame.time
        XCTAssertEqual(clock.advance(to: date, speed: 1, pointer: nil).time - before, 0.005, accuracy: 1e-4)
    }

    func testClockLeansTowardThePointerAndEasesBack() {
        let clock = TunnelClock()
        var date = Date(timeIntervalSinceReferenceDate: 0)
        _ = clock.advance(to: date, speed: 1, pointer: nil)
        for _ in 0..<600 {
            date += 1.0 / 60
            _ = clock.advance(to: date, speed: 1, pointer: CGPoint(x: 1, y: -1))
        }
        XCTAssertEqual(clock.frame.steer.x, 0.25, accuracy: 0.001)
        XCTAssertEqual(clock.frame.steer.y, -0.25, accuracy: 0.001)
        for _ in 0..<600 {
            date += 1.0 / 60
            _ = clock.advance(to: date, speed: 1, pointer: nil)
        }
        XCTAssertEqual(clock.frame.steer.x, 0, accuracy: 0.001)
    }
}
