import XCTest
@testable import CatPaw

final class PlayTests: XCTestCase {
    private let away = CGPoint(x: 400, y: 500)
    private let room = CGRect(x: -700, y: 0, width: 1400, height: 850)

    // MARK: Gifts

    private func gift(_ edge: Edge = .top) -> GiftPlayer {
        var rng = SeededGenerator(seed: 1)
        return GiftPlayer(.key, edge: edge, temperament: .feline, using: &rng)
    }

    func testAGiftCanBeKept() {
        var player = gift()
        while player.time < 4 { player.advance(1.0 / 60, cursor: away) }
        let spot = player.spot
        XCTAssertGreaterThan(spot.y, 100)
        XCTAssertFalse(player.catchesClick(at: CGPoint(x: spot.x + 60, y: spot.y)))
        player.poke(at: CGPoint(x: spot.x + 60, y: spot.y))
        XCTAssertEqual(player.collectHappenings(), [])
        XCTAssertTrue(player.catchesClick(at: spot))
        player.poke(at: spot)
        player.poke(at: spot)
        XCTAssertEqual(player.collectHappenings(), [.gift], "one gift, however often you click it")
        XCTAssertFalse(player.catchesClick(at: spot), "it is yours now")
        while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertLessThan(player.time, 7)
    }

    func testAGiftIsPushedWithThePalmDown() {
        for style in PawStyle.allCases {
            var player = gift()
            while !player.isFinished, player.time < 40 {
                player.advance(1.0 / 60, cursor: away)
                guard !player.hasLeft, let paw = player.drawings(Look(coat: .ginger, style: style), in: .identity).last else { continue }
                XCTAssertFalse(paw.shapes.contains { $0.tint == Coat.ginger.palette.beans }, "\(style) shows its beans")
            }
        }
    }

    func testAnIgnoredGiftGoesHome() {
        var player = gift()
        while !player.isFinished, player.time < 40 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertTrue((8...11).contains(player.time), "took \(player.time)")
        XCTAssertLessThan(player.spot.y, -20)
        XCTAssertNil(player.kept)
        XCTAssertEqual(player.collectHappenings(), [])
    }

    func testAGiftIsLeftAloneWhileYouThinkAboutIt() {
        for temperament in Temperament.allCases {
            var rng = SeededGenerator(seed: 1)
            var player = GiftPlayer(.key, edge: .top, temperament: temperament, using: &rng)
            var alone = 0.0, offered = 0.0
            while !player.isFinished, player.time < 40 {
                player.advance(1.0 / 60, cursor: away)
                if player.catchesClick(at: player.spot) { offered += 1.0 / 60 }
                if player.paw.body.pose.y < -60, player.spot.y > 100 { alone += 1.0 / 60 }
            }
            XCTAssertGreaterThan(alone, 2, "\(temperament): the paw should not hang around")
            XCTAssertGreaterThan(offered, 5, "\(temperament): long enough to get there with the mouse")
        }
    }

    // MARK: Yarn

    func testTheBallStaysInTheRoomAndGoesHome() {
        for seed in 1...8 as ClosedRange<UInt64> {
            var player = yarn(in: room, seed: seed)
            var happenings: [Happening] = []
            while !player.hasLeft, player.time < 90 {
                player.advance(1.0 / 60, cursor: away)
                happenings += player.collectHappenings()
                let ball = player.yarn.ball
                XCTAssert(ball.x.isFinite && ball.y.isFinite)
                XCTAssert(abs(ball.x) <= 700 && ball.y <= 850, "\(ball) is outside")
            }
            XCTAssertTrue(player.hasLeft, "seed \(seed) never ended")
            XCTAssertLessThan(player.yarn.ball.y, -Yarn.radius + 8, "seed \(seed) left the ball behind")
            XCTAssertGreaterThan(player.hits, 1)
            XCTAssertEqual(happenings, [.yarn])
        }
    }

    func testTheBallCanBeThrownAndIsReeledIn() {
        var player = yarn(in: room)
        while player.time < 0.7 { player.advance(1.0 / 60, cursor: away) }
        func ball() -> CGPoint { CGPoint(x: player.yarn.ball.x, y: player.yarn.ball.y) }
        XCTAssertFalse(player.catchesClick(at: CGPoint(x: ball().x + 80, y: ball().y)))
        XCTAssertTrue(player.catchesClick(at: ball()))
        player.poke(at: ball())
        XCTAssertTrue(player.isHeld)
        let start = ball()
        while player.time < 1.1 {
            player.advance(1.0 / 60, cursor: CGPoint(x: start.x + (player.time - 0.7) * 1400, y: start.y + (player.time - 0.7) * 700))
        }
        XCTAssertGreaterThan(hypot(ball().x - start.x, ball().y - start.y), 300, "it should follow the hand")
        let thrown = ball()
        player.release()
        while player.time < 1.17 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertGreaterThan(ball().x, thrown.x + 40, "it should keep going")
        var nearest = Double.infinity
        while !player.hasLeft, player.time < 12 {
            player.advance(1.0 / 60, cursor: away)
            nearest = min(nearest, hypot(ball().x, ball().y))
        }
        XCTAssertLessThan(nearest, 265, "the cat should have pulled it back")
    }

    func testItTakesBreaksAndStaysLongerWhenYouPlayAlong() {
        var lazy = yarn(in: room), breaks = 0, isBack = true
        while !lazy.hasLeft, lazy.time < 60 {
            lazy.advance(1.0 / 60, cursor: away)
            let isResting = lazy.time > 2 && lazy.paw.body.pose.y < -60 && lazy.yarn.ball.y > 80
            if isResting, isBack { breaks += 1 }
            isBack = !isResting
        }
        XCTAssertGreaterThan(breaks, 0)

        var keen = yarn(in: room)
        while !keen.hasLeft, keen.time < 60 {
            if !keen.isHeld { keen.poke(at: CGPoint(x: keen.yarn.ball.x, y: keen.yarn.ball.y)) }
            keen.advance(1.0 / 60, cursor: CGPoint(x: 0, y: 180))
            if Int(keen.time * 60).isMultiple(of: 60) { keen.release() }
            if keen.time > 16, !keen.isHeld { XCTAssertFalse(keen.catchesClick(at: CGPoint(x: keen.yarn.ball.x, y: keen.yarn.ball.y))) }
        }
        XCTAssertGreaterThan(keen.time, lazy.time + 2)
        XCTAssertLessThan(keen.time, 30, "but not all day")
    }

    func testTheBallCannotBeHeldForever() {
        var player = yarn(in: room)
        while player.time < 0.7 { player.advance(1.0 / 60, cursor: away) }
        let ball = CGPoint(x: player.yarn.ball.x, y: player.yarn.ball.y)
        player.poke(at: ball)
        // Out of the paw's reach, and out of the room besides.
        while !player.hasLeft, player.time < 90 { player.advance(1.0 / 60, cursor: CGPoint(x: 5000, y: 5000)) }
        XCTAssertLessThan(player.time, 25)
    }

    func testRoomsHaveTheRightShape() {
        let display = CGRect(x: 100, y: 50, width: 1500, height: 900)
        func room(_ edge: Edge, _ x: CGFloat, _ y: CGFloat) -> CGRect { Perch(edge: edge, origin: CGPoint(x: x, y: y), display: display).room(scale: 2) }
        func check(_ a: CGRect, _ b: CGRect, line: UInt = #line) {
            for (p, q) in [(a.minX, b.minX), (a.minY, b.minY), (a.width, b.width), (a.height, b.height)] { XCTAssertEqual(p, q, accuracy: 0.001, line: line) }
        }
        check(room(.top, 600, 950), CGRect(x: -250, y: 0, width: 750, height: 450))
        check(room(.bottom, 600, 50), CGRect(x: -500, y: 0, width: 750, height: 450))
        check(room(.left, 100, 350), CGRect(x: -150, y: 0, width: 450, height: 750))
        check(room(.right, 1600, 350), CGRect(x: -300, y: 0, width: 450, height: 750))
        // Under the notch, what is beside it doesn't count.
        check(room(.top, 600, 920), CGRect(x: -250, y: 0, width: 750, height: 435))
    }
}

/// Apart from the others, so that they can run side by side.
final class YarnTests: XCTestCase {
    private let room = CGRect(x: -700, y: 0, width: 1400, height: 850)

    /// However it is thrown, the game has to end: nothing else can come out until then.
    func testAwkwardThrowsStillEnd() {
        let cursors = [(400, 10), (-400, 10), (900, 0), (-900, 0), (0, 0), (60, -30), (690, 840)].map { CGPoint(x: $0.0, y: $0.1) }
        for cursor in cursors {
            var player = yarn(in: room, toward: cursor)
            while !player.hasLeft, player.time < 90 { player.advance(1.0 / 60, cursor: cursor) }
            XCTAssertLessThan(player.time, 16, "rolled out toward \(cursor)")
        }
        // Dropped right by the edge, over and over.
        var player = yarn(in: room)
        while !player.hasLeft, player.time < 90 {
            let ball = CGPoint(x: player.yarn.ball.x, y: player.yarn.ball.y), spot = CGPoint(x: 300, y: 0)
            if player.time > 1, !player.isHeld, player.time < 26 { player.poke(at: ball) }
            if hypot(ball.x - spot.x, ball.y - Yarn.radius) < 8 { player.release() }
            player.advance(1.0 / 60, cursor: spot)
        }
        XCTAssertLessThan(player.time, 30, "dropped by the edge")
    }

    /// Where they cross the bottom of the notch, ball and thread may be no wider than what hides them.
    func testYarnComesStraightOutOfTheNotch() {
        for x in [-900.0, 900] {
            for isDragged in [false, true] {
                var player = yarn(in: room, toward: CGPoint(x: x, y: 0)), widest = 0.0
                while !player.hasLeft, player.time < 45 {
                    if isDragged, player.time > 1, !player.isHeld { player.poke(at: CGPoint(x: player.yarn.ball.x, y: player.yarn.ball.y)) }
                    player.advance(1.0 / 60, cursor: CGPoint(x: x, y: 0))
                    // All but the paw, which is on top.
                    for shape in player.drawings(Look(coat: .ginger, style: .jelly), in: .identity).dropLast().flatMap(\.shapes) {
                        guard shape.path.boundingBoxOfPath.minY < 0.5 else { continue }
                        let slice = shape.path.intersection(CGPath(rect: CGRect(x: -1000, y: 0, width: 2000, height: 0.5), transform: nil))
                        if !slice.isEmpty { widest = max(widest, -slice.boundingBoxOfPath.minX, slice.boundingBoxOfPath.maxX) }
                    }
                }
                XCTAssertLessThanOrEqual(widest, Act.yarn.halfWidth!, "toward \(x), dragged: \(isDragged)")
            }
        }
    }
}

private func yarn(in room: CGRect, toward cursor: CGPoint = CGPoint(x: 80, y: 220), seed: UInt64 = 1) -> YarnPlayer {
    var rng = SeededGenerator(seed: seed)
    return YarnPlayer(room: room, toward: cursor, temperament: .feline, using: &rng)
}
