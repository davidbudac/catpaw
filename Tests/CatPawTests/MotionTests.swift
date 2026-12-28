import XCTest
@testable import CatPaw

final class MotionTests: XCTestCase {
    private func player(_ move: Move, seed: UInt64 = 1, _ temperament: Temperament = .feline) -> PerformancePlayer {
        var rng = SeededGenerator(seed: seed)
        return PerformancePlayer(Choreography.perform(move, using: &rng), temperament: temperament)
    }

    func testEveryMoveAppearsStaysSaneAndLeaves() {
        for move in Move.allCases {
            for temperament in Temperament.allCases {
                for seed in 1...5 as ClosedRange<UInt64> {
                    var player = player(move, seed: seed, temperament)
                    var deepest = -Double.infinity
                    while !player.isFinished, player.time < 15 {
                        player.advance(1.0 / 60, cursor: CGPoint(x: 120, y: 260))
                        for paw in player.paws {
                            let pose = paw.pose
                            deepest = max(deepest, pose.y)
                            XCTAssert((0.6...1.6).contains(pose.squash), "\(move) \(temperament) squash \(pose.squash)")
                            XCTAssertLessThan(abs(pose.wrist), 1.2, "\(move) \(temperament)")
                            XCTAssertLessThan(pose.y, 330, "\(move) \(temperament)")
                        }
                    }
                    XCTAssert(player.isFinished, "\(move) \(temperament) never left")
                    XCTAssertGreaterThan(deepest, -20, "\(move) never showed")
                }
            }
        }
    }

    func testBoopLandsToesOnTheCursor() {
        let cursor = CGPoint(x: -90, y: 210)
        var player = player(.boop)
        var closest = Double.infinity
        while !player.isFinished {
            player.advance(1.0 / 120, cursor: cursor)
            let pose = player.paws[0].body.pose
            let angle = atan2(pose.x, pose.y + Reach.shoulderDepth)
            if pose.lift < 0.15, pose.y > 100 {
                closest = min(closest, hypot(pose.x + sin(angle) * Reach.toes - cursor.x,
                                             pose.y + cos(angle) * Reach.toes - cursor.y))
            }
        }
        XCTAssertLessThan(closest, 6)
    }

    func testFollowsAMovingCursor() {
        var player = player(.chase)
        while player.time < 1.2 { player.advance(1.0 / 60, cursor: CGPoint(x: -200, y: 250)) }
        XCTAssertLessThan(player.paws[0].body.pose.x, -120)
        while player.time < 2 { player.advance(1.0 / 60, cursor: CGPoint(x: 200, y: 250)) }
        XCTAssertGreaterThan(player.paws[0].body.pose.x, 120)
    }

    func testReachIsLimited() {
        let far = Reach.palm(touching: CGPoint(x: 5000, y: 5000))
        XCTAssertEqual(hypot(far.x, far.y + Reach.shoulderDepth), Reach.maximum, accuracy: 0.001)
        let sideways = Reach.palm(touching: CGPoint(x: 900, y: 0))
        XCTAssertEqual(atan2(sideways.x, sideways.y + Reach.shoulderDepth), Reach.maximumAngle, accuracy: 0.001)
        XCTAssertGreaterThan(Reach.palm(touching: CGPoint(x: 0, y: -50)).y, 0)
    }

    func testLandsOnEverythingItClaimsToReachAndGivesUpBeyond() {
        let near = CGPoint(x: 80, y: 225), far = CGPoint(x: 80, y: 340)
        XCTAssertTrue(Reach.covers(near))
        XCTAssertFalse(Reach.covers(far))
        XCTAssertTrue(Move.outOfReach.allSatisfy { !$0.isAtCursor })

        var player = player(.bap), closest = Double.infinity
        while !player.isFinished {
            player.advance(1.0 / 120, cursor: near)
            let pose = player.paws[0].body.pose
            let angle = atan2(pose.x, pose.y + Reach.shoulderDepth)
            closest = min(closest, hypot(pose.x + sin(angle) * Reach.toes - near.x, pose.y + cos(angle) * Reach.toes - near.y))
        }
        XCTAssertLessThan(closest, 12)
    }

    func testZoomiesGoEverywhereOneAtATime() {
        for temperament in Temperament.allCases {
            for seed in 1...6 as ClosedRange<UInt64> {
                var player = player(.zoomies, seed: seed, temperament)
                var spots: [Double] = [], last = -1, isOut = false, gaps = 0
                while !player.isFinished, player.time < 15 {
                    player.advance(1.0 / 60, cursor: .zero)
                    let out = player.paws.indices.filter { player.paws[$0].body.pose.y > 60 }
                    XCTAssertLessThan(out.count, 2, "it has only so many paws")
                    let isShowing = player.paws.contains { $0.body.pose.y > -30 }
                    if isOut, !isShowing { gaps += 1 }
                    isOut = isShowing
                    if let i = out.first, i != last {
                        last = i
                        spots.append(player.paws[i].shoulder)
                    }
                }
                XCTAssertTrue((4...6).contains(spots.count), "\(spots)")
                XCTAssertGreaterThanOrEqual(Set(spots.map { Int($0 / 10) }).count, 3, "\(spots)")
                for (a, b) in zip(spots, spots.dropFirst()) { XCTAssertLessThan(a * b, 0, "from side to side") }
                XCTAssertGreaterThanOrEqual(gaps, spots.count, "gone in between")
            }
        }
    }

    func testGrabbyPawsOnlyWantIt() {
        for cursor in [CGPoint(x: 60, y: 220), CGPoint(x: 0, y: 40), CGPoint(x: -900, y: 500), CGPoint(x: 900, y: 0)] {
            var player = player(.grabby), grabs = 0, isOpen = false
            while !player.isFinished, player.time < 15 {
                player.advance(1.0 / 60, cursor: cursor)
                XCTAssertEqual(player.prints, [], "\(cursor)")
                let splay = player.paws[0].body.pose.splay
                if isOpen, splay < -0.5 { grabs += 1 }
                isOpen = splay > 0.5 || isOpen && splay >= -0.5
            }
            XCTAssertTrue(player.isFinished)
            XCTAssertGreaterThanOrEqual(grabs, 4)
        }
    }

    // MARK: Whims

    private func whims(_ move: Move, count: Int = 400) -> [(plain: Performance, whim: Performance)] {
        (1...UInt64(count)).map { seed in
            var a = SeededGenerator(seed: seed), b = SeededGenerator(seed: seed)
            return (Choreography.perform(move, using: &a), Choreography.perform(move, hasWhims: true, using: &b))
        }
    }

    func testNowAndThenATrickGoesDifferently() {
        for move in [Move.boop, .bap, .chase, .investigate, .wave] {
            let odd = whims(move).filter { $0.plain != $0.whim }.count
            let expected = [.boop, .bap].contains(move) ? 80 : 40
            XCTAssertTrue((expected / 2...expected * 2).contains(odd), "\(move): \(odd) of 400")
        }
        for move in [Move.toes, .peek, .knead, .stretch, .zoomies, .grabby] {
            XCTAssertTrue(whims(move).allSatisfy { $0.plain == $0.whim }, "\(move)")
        }
        XCTAssertEqual(whims(.boop).map(\.whim), whims(.boop).map(\.whim), "a seed decides everything")
    }

    func testAWhimStillEndsBehindTheEdge() {
        for move in [Move.boop, .bap, .chase, .investigate, .wave] {
            for temperament in Temperament.allCases {
                for (plain, whim) in whims(move, count: 100) where plain != whim {
                    XCTAssertEqual(whim.parts[0].beats.last?.aim, .hidden)
                    var player = PerformancePlayer(whim, temperament: temperament)
                    while !player.hasLeft, player.time < 15 { player.advance(1.0 / 60, cursor: CGPoint(x: 120, y: 260)) }
                    XCTAssertLessThan(player.time, 9.5, "\(move) \(temperament)")
                    XCTAssertLessThan(player.paws[0].body.pose.y, Pose.hiddenDepth)
                }
            }
        }
    }

    func testAnEncoreComesBackOut() {
        for move in [Move.boop, .bap, .wave] {
            for temperament in Temperament.allCases {
                var rng = SeededGenerator(seed: 1)
                var player = PerformancePlayer(Choreography.encore(Choreography.perform(move, using: &rng)), temperament: temperament)
                var visits = 0, isOut = false
                while !player.isFinished, player.time < 15 {
                    player.advance(1.0 / 60, cursor: CGPoint(x: 120, y: 260))
                    let y = player.paws[0].body.pose.y
                    if !isOut, y > 40 { visits += 1 }
                    isOut = y > 40 || isOut && y > Pose.hiddenDepth
                }
                XCTAssertEqual(visits, 2, "\(move) \(temperament)")
            }
        }
    }

    func testReduceMotionHasNoWhims() {
        // Without being asked for them, a visitor has none.
        for move in Move.calm {
            for seed in 1...60 as ClosedRange<UInt64> {
                var a = SeededGenerator(seed: seed), b = a
                var plain = PerformancePlayer(Choreography.perform(move, using: &a), temperament: .feline)
                var calm = Act.move(move).visitor(from: .top, in: .zero, toward: .zero, temperament: .feline, using: &b)
                while !plain.isFinished { plain.advance(1.0 / 60, cursor: CGPoint(x: 400, y: 500)) }
                while !calm.isFinished, calm.time < 15 { calm.advance(1.0 / 60, cursor: CGPoint(x: 400, y: 500)) }
                XCTAssertEqual(plain.time, calm.time, "\(move) \(seed)")
            }
        }
    }

    func testMotionIsIndependentOfRefreshRate() {
        var slow = player(.bap), fast = player(.bap)
        for _ in 0..<60 { slow.advance(1.0 / 60, cursor: CGPoint(x: 50, y: 200)) }
        for _ in 0..<120 { fast.advance(1.0 / 120, cursor: CGPoint(x: 50, y: 200)) }
        XCTAssertEqual(slow.paws[0].body.pose.y, fast.paws[0].body.pose.y, accuracy: 2)
    }

    func testPokeOnlyCountsOnThePawAndSendsItHome() {
        var player = player(.boop)
        XCTAssertFalse(player.isTouching(.zero), "hidden paws can't be poked")
        while player.time < 1 { player.advance(1.0 / 60, cursor: CGPoint(x: 0, y: 260)) }
        XCTAssertTrue(player.isTouching(player.paws[0].body.pose.palm))
        XCTAssertFalse(player.isTouching(CGPoint(x: 300, y: 260)))
        player.flinch()
        while !player.isFinished, player.time < 5 { player.advance(1.0 / 60, cursor: CGPoint(x: 0, y: 260)) }
        XCTAssertLessThan(player.time, 1.6)
    }

    func testReactionsNeverRepeatAndIgnoreIdleOnlyMoves() {
        var rng = SeededGenerator(seed: 3)
        var last: Move?
        var seen = Set<Move>()
        for _ in 0..<500 {
            let move = Move.reaction(after: last, using: &rng)
            XCTAssertNotEqual(move, last)
            last = move
            seen.insert(move)
        }
        XCTAssertEqual(seen, Set(Move.allCases).subtracting([.stretch]))
    }
}
