import XCTest
@testable import CatPaw

/// What paws and tails do by themselves, on top of what they are told.
final class LimbFlexTests: XCTestCase {
    func testToesStayBehindAndSpreadWhenItStops() {
        var body = SpringPose(Pose(y: 90)), flex = PawFlex()
        var behind = 0.0, spread = 0.0
        for _ in 0..<480 {
            body.step(toward: Pose(x: 60, y: 90), spring: .quick, dt: 1.0 / 480)
            flex.step(1.0 / 480, body: body)
            behind = min(behind, flex.trail)
            spread = max(spread, flex.trail)
        }
        XCTAssertLessThan(behind, -0.05, "it goes right, they point left")
        XCTAssertGreaterThan(spread, 0.02, "and past it")
        XCTAssertEqual(flex.trail, 0, accuracy: 0.01)
        XCTAssertEqual(hypot(flex.beans.x, flex.beans.y), 0, accuracy: 0.1)
    }

    func testBeansFlattenWhenItLands() {
        var body = SpringPose(Pose(y: 90, lift: 1)), flex = PawFlex(), most = 0.0
        for _ in 0..<240 {
            body.step(toward: Pose(y: 90, lift: 0), spring: .quick, dt: 1.0 / 480)
            flex.step(1.0 / 480, body: body)
            most = max(most, flex.press)
        }
        XCTAssertGreaterThan(most, 0.3)
    }

    /// The end of the tail finds out last where the rest is going.
    func testACurlRunsDownTheTail() {
        var rng = SeededGenerator(seed: 1)
        var tail = TailPlayer(temperament: .feline, using: &rng)
        func bend() -> (Double, Double) {
            let spine = tail.spine
            return (spine[20].heading, spine[40].heading)
        }
        while tail.time < 2.4 { tail.advance(1.0 / 60, cursor: CGPoint(x: 400, y: 500)) }
        let before = bend()
        tail.flick()
        var middle: Double?, end: Double?
        while tail.time < 3 {
            tail.advance(1.0 / 60, cursor: CGPoint(x: 400, y: 500))
            let now = bend()
            if middle == nil, now.0 * before.0 < 0 { middle = tail.time }
            if end == nil, now.1 * before.1 < 0 { end = tail.time }
        }
        XCTAssertNotNil(middle)
        XCTAssertGreaterThan(end ?? 0, middle ?? 9)
    }
}
