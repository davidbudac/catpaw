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
        let cursor = CGPoint(x: -110, y: 300)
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
        let near = CGPoint(x: 80, y: 590), far = CGPoint(x: 80, y: 760)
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
