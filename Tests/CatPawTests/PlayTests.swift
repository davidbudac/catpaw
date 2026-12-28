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

    func testBeansOnlyShowWhenThePawIsHeldUp() {
        let look = Look(coat: .ginger, style: .jelly), beans = Coat.ginger.palette.beans
        func showsBeans(_ visitor: some Visitor) -> Bool {
            var visitor = visitor, isShowing = false
            var time = 0.0
            while !visitor.isFinished, time < 20 {
                visitor.advance(1.0 / 60, cursor: CGPoint(x: 40, y: 170))
                time += 1.0 / 60
                // Prints lie flat, and are darker anyway.
                isShowing = isShowing || visitor.drawings(look, in: .identity).contains { $0.lift != nil && $0.shapes.contains { $0.tint == beans } }
            }
            return isShowing
        }
        var rng = SeededGenerator(seed: 1)
        for move in Move.allCases {
            let player = PerformancePlayer(Choreography.perform(move, using: &rng), temperament: .feline)
            XCTAssertEqual(showsBeans(player), move == .wave || move == .grabby, "\(move)")
        }
        XCTAssertFalse(showsBeans(TreatPlayer(edge: .top, temperament: .feline, using: &rng)), "treat")
        XCTAssertFalse(showsBeans(LaserPlayer(temperament: .feline, using: &rng)), "laser")
        XCTAssertFalse(showsBeans(ChaseTailPlayer(temperament: .feline, using: &rng)), "tail")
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

    // MARK: Thefts

    private func thief(_ edge: Edge = .top, seed: UInt64 = 1, _ temperament: Temperament = .feline) -> TheftPlayer {
        var rng = SeededGenerator(seed: seed)
        return TheftPlayer(.key, edge: edge, in: room, temperament: temperament, using: &rng)
    }

    func testItMakesOffWithTheLoot() {
        for temperament in Temperament.allCases {
            for seed in 1...6 as ClosedRange<UInt64> {
                var player = thief(seed: seed, temperament)
                let bed = player.spot
                var last = bed, isHeld = false, warning = 0.0
                while !player.isFinished, player.time < 20 {
                    player.advance(1.0 / 240, cursor: away)
                    if player.catchesClick(at: player.spot) { warning += 1.0 / 240 }
                    if !player.isGrabbing { XCTAssertEqual(player.spot, bed, "nothing moves until it is held") }
                    if player.isGrabbing, !isHeld {
                        isHeld = true
                        let toes = player.paw.held(SIMD2(0, 42))
                        XCTAssertLessThan(hypot(toes.x - bed.x, toes.y - bed.y), 30, "\(temperament) grabs thin air")
                    }
                    // Slow and smooth, but for the getaway.
                    XCTAssertLessThan(hypot(player.spot.x - last.x, player.spot.y - last.y), player.paw.isLeaving ? 18 : 5, "it doesn't jump")
                    last = player.spot
                }
                XCTAssertTrue(isHeld)
                XCTAssertLessThan(player.spot.y, -20)
                XCTAssertGreaterThan(warning, 3, "\(temperament): long enough to get there with the mouse")
                XCTAssertEqual(player.collectHappenings(), [.theft])
            }
        }
    }

    func testTheLootLandsOnTheScreen() {
        // As close to either corner as a paw comes out.
        for corner in [CGRect(x: -80, y: 0, width: 1400, height: 850), CGRect(x: -1320, y: 0, width: 1400, height: 850)] {
            for seed in 1...40 as ClosedRange<UInt64> {
                var rng = SeededGenerator(seed: seed)
                let player = TheftPlayer(.key, edge: .top, in: corner, temperament: .feline, using: &rng)
                XCTAssertTrue(corner.insetBy(dx: TheftPlayer.margin, dy: TheftPlayer.margin).contains(player.spot), "\(player.spot)")
            }
        }
    }

    func testAThiefCanBeCaught() {
        // Before it comes out, while it looks around, and with its claws in it.
        for (moment, isHeld) in [(0.6, false), (2, false), (4, true)] {
            for edge in Edge.allCases {
                var player = thief(edge)
                while player.time < moment { player.advance(1.0 / 60, cursor: away) }
                XCTAssertEqual(player.isGrabbing, isHeld)
                let spot = player.spot
                player.poke(at: CGPoint(x: spot.x + 60, y: spot.y))
                XCTAssertNil(player.saved)
                XCTAssertTrue(player.catchesClick(at: spot))
                player.poke(at: spot)
                player.poke(at: spot)
                XCTAssertFalse(player.catchesClick(at: spot))
                while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
                XCTAssertEqual(player.spot, spot, "it lets go")
                XCTAssertLessThan(player.time, moment + 2)
                XCTAssertEqual(player.collectHappenings(), [.rescue], "caught once, and nothing stolen")
            }
        }
    }

    func testAThiefFreezesWhileYouAreClose() {
        for temperament in Temperament.allCases {
            var player = thief(.top, temperament)
            while player.time < 2.6 { player.advance(1.0 / 60, cursor: away) }
            let toes = player.paw.toes, near = CGPoint(x: toes.x, y: toes.y + 40)
            while player.time < 3.6 { player.advance(1.0 / 60, cursor: near) }
            XCTAssertTrue(player.isFrozen)
            XCTAssertLessThan(hypot(player.paw.toes.x - toes.x, player.paw.toes.y - toes.y), 1, "a statue")
            XCTAssertTrue(player.catchesClick(at: player.spot), "you can still save it")
            player.advance(1.0 / 60, cursor: away)
            XCTAssertFalse(player.isFrozen, "coast is clear")
            while player.time < 4 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertGreaterThan(hypot(player.paw.toes.x - toes.x, player.paw.toes.y - toes.y), 5)
        }
    }

    func testAThiefCannotBeStaredDownForever() {
        for temperament in Temperament.allCases {
            var player = thief(.top, temperament)
            while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: player.paw.toes) }
            XCTAssertLessThan(player.time, 9.5, "\(temperament)")
            XCTAssertEqual(player.collectHappenings(), [.theft])
        }
    }

    // MARK: Snatching the cursor

    private func snatcher(_ temperament: Temperament = .feline, seed: UInt64 = 1, in room: CGRect? = nil) -> SnatchPlayer {
        var rng = SeededGenerator(seed: seed)
        return SnatchPlayer(in: room ?? self.room, temperament: temperament, using: &rng)
    }

    private let prey = CGPoint(x: 30, y: 150)

    /// The cursor goes where it is dragged, as the stage sees to, plus
    /// whatever `hand` adds on each frame.
    private func play(_ player: inout SnatchPlayer, from start: CGPoint, until isDone: (SnatchPlayer) -> Bool = { _ in false },
                      hand: (Double) -> CGVector = { _ in .zero }) -> CGPoint {
        var cursor = start
        while !player.isFinished, !isDone(player), player.time < 20 {
            player.advance(1.0 / 60, cursor: cursor)
            cursor = player.hold ?? cursor
            if player.hold != nil {
                let push = hand(1.0 / 60)
                cursor.x += push.dx
                cursor.y += push.dy
            }
        }
        return cursor
    }

    func testItMakesOffWithTheCursor() {
        for temperament in Temperament.allCases {
            for start in [CGPoint(x: 0, y: 80), prey, CGPoint(x: -120, y: 120), CGPoint(x: 120, y: 185)] {
                for seed in 1...6 as ClosedRange<UInt64> {
                    var player = snatcher(temperament, seed: seed), cursor = start, held = 0.0
                    while !player.isFinished, player.time < 20 {
                        player.advance(1.0 / 60, cursor: cursor)
                        guard let hold = player.hold else { continue }
                        XCTAssertLessThan(hypot(hold.x - cursor.x, hold.y - cursor.y), 30, "it drags, it doesn't teleport")
                        XCTAssertGreaterThanOrEqual(hold.y, 40, "never all the way to the edge")
                        cursor = hold
                        held += 1.0 / 60
                    }
                    XCTAssertEqual(player.collectHappenings(), [.snatch], "\(temperament) \(start) \(seed)")
                    XCTAssertTrue((0.4...1.1).contains(held), "\(temperament) held on for \(held)")
                    XCTAssertGreaterThan(hypot(cursor.x - start.x, cursor.y - start.y), 25, "\(temperament) \(start)")
                    XCTAssertLessThan(player.time, 7)
                }
            }
        }
    }

    func testItWaitsAndThenStrikesInAFlash() {
        for temperament in Temperament.allCases {
            for start in [CGPoint(x: 0, y: 80), prey, CGPoint(x: -120, y: 120), CGPoint(x: 120, y: 185)] {
                var player = snatcher(temperament), struck: Double?
                _ = play(&player, from: start, until: {
                    if struck == nil, $0.paw.body.pose.y > 10 { struck = $0.time }
                    return $0.hold != nil
                })
                XCTAssertGreaterThan(struck ?? 0, 1.2, "\(temperament) \(start) gave itself away")
                XCTAssertLessThan(player.time - (struck ?? 0), 0.3, "\(temperament) \(start) was slow")
            }
        }
    }

    func testYouCanPullTheCursorFree() {
        for direction in [CGVector(dx: 8, dy: 0), CGVector(dx: -8, dy: 0), CGVector(dx: 0, dy: 8), CGVector(dx: 0, dy: -8)] {
            var player = snatcher(), pulls = 0
            _ = play(&player, from: prey, until: { $0.hold != nil })
            XCTAssertNotNil(player.hold)
            _ = play(&player, from: player.hold!, until: { $0.hold == nil }) { _ in pulls += 1; return direction }
            XCTAssertLessThan(pulls, 8, "a flick is enough")
            _ = play(&player, from: prey)
            XCTAssertTrue(player.isFinished)
            XCTAssertEqual(player.collectHappenings(), [.snatch], "once is enough")
        }
    }

    func testANudgeIsNotEnough() {
        var player = snatcher()
        _ = play(&player, from: prey, until: { $0.hold != nil })
        let caught = player.time
        _ = play(&player, from: player.hold!, until: { $0.hold == nil }) { _ in CGVector(dx: 0.8, dy: 0.5) }
        XCTAssertGreaterThan(player.time - caught, 0.4)
    }

    func testClicksComeFirst() {
        // It lets go when you click, or if a button is down.
        for isClick in [true, false] {
            var player = snatcher()
            _ = play(&player, from: prey, until: { $0.hold != nil })
            let hold = player.hold!
            if isClick { player.poke(at: hold) } else { player.letGo() }
            XCTAssertNil(player.hold)
        }
        // And it never goes for a cursor that is dragging something.
        var player = snatcher()
        while !player.isFinished, player.time < 20 {
            player.letGo()
            player.advance(1.0 / 60, cursor: prey)
            XCTAssertNil(player.hold)
        }
        XCTAssertLessThan(player.time, 7)
        XCTAssertEqual(player.collectHappenings(), [])
    }

    func testItOnlyGrabsWhatComesClose() {
        for cursor in [away, CGPoint(x: 0, y: 30), CGPoint(x: 0, y: 260), CGPoint(x: 200, y: 120)] {
            var player = snatcher()
            _ = play(&player, from: cursor)
            XCTAssertTrue(player.isFinished)
            XCTAssertEqual(player.collectHappenings(), [])
        }
        // Coming past and leaving again before it has made up its mind.
        var player = snatcher()
        while !player.isFinished, player.time < 20 {
            player.advance(1.0 / 60, cursor: (1...1.3).contains(player.time) ? prey : away)
            XCTAssertNil(player.hold)
        }
        XCTAssertTrue(player.isFinished)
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
