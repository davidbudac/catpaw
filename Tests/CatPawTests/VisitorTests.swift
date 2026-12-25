import XCTest
@testable import CatPaw

final class VisitorTests: XCTestCase {
    private let away = CGPoint(x: 400, y: 500)

    private func face(_ mood: FaceMood = .curious, _ edge: Edge = .top, seed: UInt64 = 1) -> FacePlayer {
        var rng = SeededGenerator(seed: seed)
        return FacePlayer(mood, edge: edge, temperament: .feline, using: &rng)
    }

    private func tail(seed: UInt64 = 1) -> TailPlayer {
        var rng = SeededGenerator(seed: seed)
        return TailPlayer(temperament: .feline, using: &rng)
    }

    private func bounds(_ visitor: any Visitor, _ costume: Costume? = nil) -> CGRect {
        visitor.drawings(Look(coat: .calico, style: .jelly, costume: costume), in: .identity).flatMap(\.shapes)
            .reduce(.null) { $0.union($1.path.boundingBoxOfPath) }
    }

    /// A point given in the head's upright frame.
    private func on(_ face: FacePlayer, _ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y).applying(face.headTransform) }

    // MARK: Everything

    func testEveryActStartsAndEndsOutOfSight() {
        let acts = Act.tricks + FaceMood.allCases.map(Act.face) + [.treat, .laser]
        for act in acts {
            // Only the face and the fish know which way is up.
            let isUpright = if case .face = act { true } else { act == .treat }
            for edge in isUpright ? Edge.allCases : [.top] {
                for temperament in Temperament.allCases {
                    var rng = SeededGenerator(seed: 2)
                    var visitor = act.visitor(from: edge, temperament: temperament, using: &rng)
                    for costume in Costume.allCases + [nil] where act != .treat && act != .laser {
                        XCTAssertLessThanOrEqual(bounds(visitor, costume).maxY, 0.5, "\(act) \(edge) starts in view")
                    }
                    var last = CGRect.null, deepest = -CGFloat.infinity
                    while !visitor.hasLeft, visitor.time < 40 {
                        last = bounds(visitor, .witch)
                        deepest = max(deepest, last.maxY)
                        visitor.advance(1.0 / 60, cursor: away)
                    }
                    XCTAssertTrue(visitor.hasLeft, "\(act) \(edge) \(temperament) never left")
                    XCTAssertGreaterThan(deepest, 20, "\(act) never showed")
                    if case .face = act { XCTAssertLessThan(last.maxY, 6, "\(act) \(edge) \(temperament) popped out of view") }
                    if act == .tail { XCTAssertLessThan(last.maxY, 6, "tail popped out of view") }
                }
            }
        }
    }

    // MARK: Face

    /// Where it crosses the edge of the notch, no part may be wider than that.
    func testFaceNeverShowsBesideTheNotch() {
        let notch = CGRect(x: 663, y: 950, width: 186, height: 32)
        let start = Perch(edge: .top, origin: CGPoint(x: 700, y: 950), display: CGRect(x: 0, y: 0, width: 1512, height: 982), notch: notch)
        for size in [0.7, 1.15, 1.8] {
            let (perch, scale) = start.fitting(halfWidth: Act.face(.curious).halfWidth!, scale: size)
            XCTAssertEqual(perch.origin.x, notch.midX)
            var player = face()
            while !player.isFinished, player.time < 20 {
                player.advance(1.0 / 30, cursor: CGPoint(x: 100, y: 200))
                for shape in player.drawings(Look(coat: .ginger, style: .jelly), in: .identity).prefix(1).flatMap(\.shapes) {
                    let slice = shape.path.intersection(CGPath(rect: CGRect(x: -300, y: 0, width: 600, height: 1), transform: nil))
                    guard !slice.isEmpty else { continue }
                    let reach = max(-slice.boundingBoxOfPath.minX, slice.boundingBoxOfPath.maxX) * scale
                    // Whiskers are thinner than the bezel's own shadow; allow them.
                    if shape.path.boundingBoxOfPath.height > 14 { XCTAssertLessThanOrEqual(reach, notch.width / 2, "size \(size)") }
                }
            }
        }
    }

    func testFaceIsUprightFromEveryEdge() {
        for edge in Edge.allCases {
            var player = face(.curious, edge)
            while player.time < 2.4 { player.advance(1.0 / 60, cursor: away) }
            // Through the perch's own rotation, up must be up again.
            let onScreen = player.headTransform.concatenating(CGAffineTransform(rotationAngle: edge.angle))
            XCTAssertEqual(atan2(onScreen.b, onScreen.a), 0, accuracy: 0.2, "\(edge)")
        }
    }

    func testEyesFollowTheCursor() {
        for (x, sign) in [(-300.0, -1.0), (300, 1)] {
            var player = face()
            while player.time < 2.6 { player.advance(1.0 / 60, cursor: CGPoint(x: x, y: 100)) }
            XCTAssertGreaterThan(player.pose.gaze.x * sign, 0.7)
        }
    }

    func testPettingTheFaceMakesItPurrAndStay() {
        var player = face()
        var hearts = 0
        while player.time < 10 {
            player.advance(1.0 / 60, cursor: on(player, 24 * sin(player.time * 13), -10))
            hearts = max(hearts, player.hearts.count)
        }
        XCTAssertTrue(player.isPurring)
        XCTAssertGreaterThan(hearts, 1)
        XCTAssertEqual(player.collectHappenings(), [.petted])
        while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertLessThan(player.time, 15)
    }

    func testBoopsAreFineUntilTheyAreNot() {
        var player = face()
        func wait(_ seconds: Double) {
            let end = player.time + seconds
            while player.time < end { player.advance(1.0 / 60, cursor: away) }
        }
        wait(2.6)
        XCTAssertTrue(player.catchesClick(at: on(player, 0, 22)))
        player.poke(at: on(player, 0, 22))
        player.poke(at: on(player, 0, 22))    // a double-click is one boop
        wait(0.8)
        XCTAssertEqual(player.collectHappenings(), [.noseBoop])
        player.poke(at: on(player, 0, 22))
        player.poke(at: on(player, 0, 22))
        wait(0.8)
        XCTAssertFalse(player.hasLeft)
        player.poke(at: on(player, 0, 22))
        wait(1)
        XCTAssertTrue(player.hasLeft, "the third is one too many")
    }

    // MARK: Tail

    func testPullingTheTail() {
        var player = tail()
        while player.time < 2 { player.advance(1.0 / 60, cursor: away) }
        player.poke(at: away)
        XCTAssertEqual(player.collectHappenings(), [])
        let grip = player.spine[20].point
        XCTAssertTrue(player.catchesClick(at: grip))
        player.poke(at: grip)
        let hand = CGPoint(x: 60, y: 130)
        while player.time < 2.8 { player.advance(1.0 / 60, cursor: hand) }
        let tip = player.spine.last!.point
        XCTAssertLessThan(hypot(tip.x - hand.x, tip.y - hand.y), 12, "the tip should be in your hand")
        XCTAssertEqual(player.collectHappenings(), [.tailPull])
        player.release()
        while !player.hasLeft, player.time < 10 { player.advance(1.0 / 60, cursor: hand) }
        XCTAssertLessThan(player.time, 3.8)
    }

    func testAPulledTailComesStraightOutOfTheNotch() {
        for x in [-900.0, 900] {
            var player = tail()
            while player.time < 2 { player.advance(1.0 / 60, cursor: away) }
            player.poke(at: player.spine[20].point)
            while player.time < 3.5 {
                player.advance(1.0 / 60, cursor: CGPoint(x: x, y: 0))
                for shape in player.drawings(Look(coat: .ginger, style: .jelly), in: .identity).flatMap(\.shapes) {
                    let slice = shape.path.intersection(CGPath(rect: CGRect(x: -300, y: 0, width: 600, height: 1), transform: nil))
                    guard !slice.isEmpty else { continue }
                    XCTAssertLessThanOrEqual(max(-slice.boundingBoxOfPath.minX, slice.boundingBoxOfPath.maxX), TailPlayer.halfWidth)
                }
            }
        }
    }

    func testATailCannotBeHeldForever() {
        var player = tail()
        while player.time < 2 { player.advance(1.0 / 60, cursor: away) }
        player.poke(at: player.spine[20].point)
        while !player.hasLeft, player.time < 20 { player.advance(1.0 / 60, cursor: CGPoint(x: 40, y: 150)) }
        XCTAssertLessThan(player.time, 7)
    }

    // MARK: Toys

    func testTheFishGoesHomeWithThePaw() {
        for cursor in [CGPoint(x: 120, y: 300), CGPoint(x: 0, y: 2), CGPoint(x: -2000, y: 1500)] {
            var rng = SeededGenerator(seed: 1)
            var player = TreatPlayer(edge: .top, temperament: .feline, using: &rng)
            player.advance(1.0 / 60, cursor: cursor)
            let landed = player.fish!
            XCTAssertGreaterThan(landed.y, 60)
            while player.time < 1.2 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertEqual(player.fish, landed, "it should stay where it fell, wherever the cursor goes")
            while !player.hasLeft, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertLessThan(player.fish!.y, -15)
            XCTAssertEqual(player.collectHappenings(), [.treat])
        }
    }

    func testTheLaserIsOnUntilClicked() {
        var rng = SeededGenerator(seed: 1)
        var player = LaserPlayer(temperament: .feline, using: &rng)
        while player.time < 5 { player.advance(1.0 / 60, cursor: CGPoint(x: 100, y: 300)) }
        XCTAssertEqual(player.brightness, 1)
        XCTAssertFalse(player.hasLeft)
        player.poke(at: away)
        while player.time < 6.5 { player.advance(1.0 / 60, cursor: CGPoint(x: 100, y: 300)) }
        XCTAssertEqual(player.brightness, 0)
        XCTAssertTrue(player.hasLeft)
    }
}
