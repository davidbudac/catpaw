import XCTest
import simd
@testable import CatPaw

/// How toys give way when they are hit, dropped and dragged about.
final class ToyFlexTests: XCTestCase {
    private let step = 1.0 / 480

    /// Dragged to the right for half a second, then left alone for two.
    private func drag(_ end: ToyFlex.End?, angle: Double = 0, speed: Double = 300) -> (moving: ToyFlex, after: ToyFlex) {
        var flex = ToyFlex(end), spot = CGPoint(x: 0, y: 150)
        for _ in 0..<240 {
            spot.x += speed * step
            flex.step(step, at: spot, angle: angle)
        }
        let moving = flex
        for _ in 0..<960 { flex.step(step, at: spot, angle: angle) }
        return (moving, flex)
    }

    func testTheMousesTailStaysBehind() {
        let end = Gift.mouse.end!, tip = CGPoint(x: 27, y: -8)
        for angle in stride(from: 0.0, to: 2 * .pi, by: .pi / 6) {
            let (moving, after) = drag(end, angle: angle), turn = CGAffineTransform(rotationAngle: angle)
            let before = tip.applying(turn), now = moving.bent(tip).applying(turn), root = end.root.applying(turn)
            // Unless it already does, or is pushed along tail first.
            let lean = atan2(before.y - root.y, root.x - before.x)
            if abs(lean) > 0.5, abs(lean) < 2.6 { XCTAssertLessThan(now.x, before.x - 2, "turned \(angle), it goes right and the tail points left") }
            XCTAssertLessThan(abs(atan2(now.y - root.y, root.x - now.x)), abs(lean) + 0.15, "turned \(angle)")
            XCTAssertEqual(after.bend, 0, accuracy: 0.02)
            XCTAssertEqual(after.swing, 0, accuracy: 0.01)
        }
        let nose = CGPoint(x: -22, y: 6)
        XCTAssertEqual(drag(end, angle: .pi / 2).moving.bent(nose), nose, "only the tail")
    }

    func testStiffThingsOnlySwing() {
        let (moving, after) = drag(Gift.key.end)
        XCTAssertEqual(moving.bend, 0)
        XCTAssertGreaterThan(abs(moving.swing), 0.05)
        XCTAssertEqual(after.swing, 0, accuracy: 0.01)
    }

    func testItLandsWithABump() {
        var flex = ToyFlex(ToyArtist.fishtail), smallest = 1.0, flop = 0.0
        let spot = CGPoint(x: 0, y: 150)
        for i in 0..<960 {
            flex.step(step, at: spot, angle: 0, isFalling: i < 144)
            if i < 144 { XCTAssertEqual(flex.size, 1) }
            smallest = min(smallest, flex.size)
            flop = max(flop, abs(flex.bend))
        }
        XCTAssertLessThan(smallest, 0.95)
        XCTAssertGreaterThan(flop, 0.2)
        XCTAssertEqual(flex.size, 1, accuracy: 0.01)
        XCTAssertEqual(flex.bend, 0, accuracy: 0.02)
    }

    func testItIsStraightUnderTheEdge() {
        var flex = ToyFlex(Gift.feather.end)
        for i in 0..<480 { flex.step(step, at: CGPoint(x: 0, y: 200 - Double(i) * 0.5), angle: 0) }
        XCTAssertEqual(flex.bend, 0)
        XCTAssertEqual(flex.swing, 0)
        XCTAssertEqual(flex.size, 1)
    }

    /// Flat where it is hit, wider across, and round again before long.
    func testYarnGivesWayToAPaw() {
        var ball = Yarn(room: CGRect(x: -700, y: 0, width: 1400, height: 850), rollingTo: SIMD2(0, 200))
        for _ in 0..<1920 { ball.step(step); ball.wobble(step, isHeld: false) }
        XCTAssertLessThan(simd_length(ball.shape.squash), 0.01)
        ball.dent(along: SIMD2(0, 1), 11)
        var flattest = 0.0, longest = 0.0
        for _ in 0..<960 {
            ball.wobble(step, isHeld: false)
            flattest = max(flattest, ball.shape.squash.x)
            longest = max(longest, -ball.shape.squash.x)
        }
        XCTAssertGreaterThan(flattest, 0.15)
        XCTAssertGreaterThan(longest, 0.04, "and past it")
        XCTAssertLessThan(simd_length(ball.shape.squash), 0.01)
    }

    /// Thrown at every wall: flat against it, and never more than so much out of shape.
    func testYarnBouncesOffFlat() {
        for (way, isAcross) in [(SIMD2(1.0, 0.0), true), (SIMD2(-1, 0), true), (SIMD2(0, 1), false), (SIMD2(0, -1), false)] {
            var ball = Yarn(room: CGRect(x: -200, y: 0, width: 400, height: 400), rollingTo: SIMD2(0, 200))
            for _ in 0..<1920 { ball.step(step) }
            ball.velocity = way * 1500
            var flattest = 0.0
            for _ in 0..<240 {
                let before = simd_dot(ball.velocity, way)
                ball.step(step)
                ball.wobble(step, isHeld: false)
                let squash = ball.shape.squash
                XCTAssertLessThanOrEqual(simd_length(squash), 0.261)
                if before < 0 { flattest = max(flattest, isAcross ? -squash.x : squash.x) }
            }
            XCTAssertGreaterThan(flattest, 0.1, "\(way)")
        }
    }

    /// There is as much of it as before, and it doesn't lean.
    func testASquashedBallIsAsLarge() {
        func area(_ squash: SIMD2<Double>) -> CGRect {
            let shapes = YarnArtist.ball(at: .zero, radius: 26, squash: squash, turn: simd_quatd(angle: 0, axis: SIMD3(0, 0, 1)), tint: YarnArtist.tints[0], transform: .identity)
            return shapes.map(\.path.boundingBoxOfPath).reduce(CGRect.null) { $0.union($1) }
        }
        let round = area(.zero), flat = area(SIMD2(0.25, 0))
        XCTAssertGreaterThan(flat.width, round.width * 1.2)
        XCTAssertLessThan(flat.height, round.height * 0.85)
        XCTAssertEqual(flat.width * flat.height, round.width * round.height, accuracy: round.width * round.height * 0.03)
    }
}
