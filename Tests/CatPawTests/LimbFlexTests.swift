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

    // MARK: A bottle brush

    private let away = CGPoint(x: 400, y: 500)

    private func tail(seed: UInt64 = 1, _ temperament: Temperament = .feline, until time: Double = 2) -> TailPlayer {
        var rng = SeededGenerator(seed: seed)
        var tail = TailPlayer(temperament: temperament, using: &rng)
        while tail.time < time { tail.advance(1.0 / 60, cursor: away) }
        return tail
    }

    func testItsFurStandsUpWhenYouComeCloseAndSettlesSlowly() {
        var tail = tail(until: 1.5), most = 0.0
        XCTAssertEqual(tail.puff, 0, "nobody is bothering it")
        while tail.time < 1.9 {
            tail.advance(1.0 / 60, cursor: tail.spine[25].point)
            most = max(most, tail.puff)
        }
        XCTAssertGreaterThan(most, 0.5)
        XCTAssertLessThan(most, 0.85, "it could be worse")
        while tail.time < 2.2 { tail.advance(1.0 / 60, cursor: away) }
        XCTAssertGreaterThan(tail.puff, 0.2, "it isn't sure yet")
        while tail.time < 5 { tail.advance(1.0 / 60, cursor: away) }
        XCTAssertFalse(tail.hasLeft)
        XCTAssertLessThan(tail.puff, 0.05)
    }

    func testPullingItIsWorse() {
        var tail = tail()
        tail.poke(at: tail.spine[25].point)
        while tail.time < 2.6 { tail.advance(1.0 / 60, cursor: CGPoint(x: 40, y: 170)) }
        XCTAssertGreaterThan(tail.puff, 0.9)
        tail.release()
        tail.advance(1.0 / 60, cursor: away)
        XCTAssertGreaterThan(tail.puff, 0.9, "it leaves like that")
    }

    func testItsOwnPawCountsToo() {
        var rng = SeededGenerator(seed: 1)
        var player = ChaseTailPlayer(temperament: .feline, using: &rng), most = 0.0
        while !player.tail.hasLeft, player.time < 20 {
            player.advance(1.0 / 60, cursor: CGPoint(x: 900, y: 800))
            if player.hits == 0 { XCTAssertEqual(player.tail.puff, 0) }
            most = max(most, player.tail.puff)
        }
        XCTAssertGreaterThan(most, 0.5)
    }

    /// Wide where it hangs free, as slim as ever where it comes out.
    func testThereIsRoomForAllThatFur() {
        func width(_ puff: Double, _ spine: [(point: CGPoint, heading: Double)], at y: CGFloat) -> CGFloat {
            TailArtist.shapes(along: spine, puff: puff, coat: .ginger, transform: .identity).map {
                $0.path.intersection(CGPath(rect: CGRect(x: -300, y: y, width: 600, height: 1), transform: nil)).boundingBoxOfPath
            }.filter { !$0.isNull }.map(\.width).max() ?? 0
        }
        for seed in 1...4 as ClosedRange<UInt64> {
            var tail = tail(seed: seed)
            tail.poke(at: tail.spine[25].point)
            for x in [-900.0, 0, 900] {
                let until = tail.time + 0.6
                while tail.time < until { tail.advance(1.0 / 60, cursor: CGPoint(x: x, y: x == 0 ? 180 : 0)) }
                XCTAssertEqual(width(1.25, tail.spine, at: 0), width(0, tail.spine, at: 0), accuracy: 0.5, "\(seed) \(x)")
                if x == 0 { XCTAssertGreaterThan(width(1, tail.spine, at: 110), width(0, tail.spine, at: 110) * 1.5) }
            }
        }
    }
}
