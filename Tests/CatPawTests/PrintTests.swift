import XCTest
@testable import CatPaw

final class PrintTests: XCTestCase {
    private func player(_ move: Move, _ temperament: Temperament = .feline) -> PerformancePlayer {
        var rng = SeededGenerator(seed: 1)
        return PerformancePlayer(Choreography.perform(move, using: &rng), temperament: temperament)
    }

    func testOnlyTapsLeavePrintsAndTheyLieOnTheCursor() {
        let cursor = CGPoint(x: 60, y: 220)
        for move in Move.allCases {
            for temperament in Temperament.allCases {
                var player = player(move, temperament)
                var seen: [PawPrint] = []
                while !player.isFinished, player.time < 20 {
                    player.advance(1.0 / 60, cursor: cursor)
                    seen += player.prints.filter { $0.age < 1.0 / 60 }
                }
                XCTAssertTrue(player.isFinished)
                XCTAssertEqual(seen.isEmpty, !move.isAtCursor, "\(move) \(temperament)")
                for print in seen {
                    // The toes land on the cursor, so the palm is a toe's length away.
                    let distance = hypot(print.pose.x - cursor.x, print.pose.y - cursor.y)
                    XCTAssertLessThan(abs(distance - Reach.toes), 20, "\(move) \(temperament)")
                }
            }
        }
    }

    func testBapsLandOnBothSidesOfTheCursor() {
        let cursor = CGPoint(x: 0, y: 200)
        for temperament in Temperament.allCases {
            for seed in 1...20 as ClosedRange<UInt64> {
                var rng = SeededGenerator(seed: seed)
                var player = PerformancePlayer(Choreography.perform(.bap, using: &rng), temperament: temperament)
                var left = false, right = false
                while !player.isFinished, player.time < 20 {
                    player.advance(1.0 / 60, cursor: cursor)
                    left = left || player.prints.contains { $0.pose.x < -15 }
                    right = right || player.prints.contains { $0.pose.x > 15 }
                }
                XCTAssertTrue(left && right, "\(temperament) seed \(seed)")
            }
        }
    }

    func testScratchesAreMadeByBothPawsAndFade() {
        for temperament in Temperament.allCases {
            var player = player(.scratch, temperament), made: [Scratch] = [], faintest = 1.0
            while !player.isFinished, player.time < 20 {
                player.advance(1.0 / 60, cursor: CGPoint(x: 400, y: 500))
                made += player.scratches.filter { $0.age < 1.0 / 60 }
                if player.hasLeft { faintest = min(faintest, player.scratches.map(\.opacity).min() ?? 1) }
            }
            XCTAssertTrue(player.isFinished)
            XCTAssertEqual(made.filter { $0.shoulder < 0 }.count, 3, "\(temperament)")
            XCTAssertEqual(made.filter { $0.shoulder > 0 }.count, 3, "\(temperament)")
            for scratch in made {
                XCTAssertGreaterThan(scratch.poses[0].y - scratch.poses.last!.y, 35, "\(temperament): too short to see")
            }
            XCTAssertLessThan(faintest, 0.1, "they should fade, not vanish")
        }
    }

    func testPrintsNeverOverlapAndFadeAfterThePawHasLeft() {
        var player = player(.chase)
        var most = 0, faintest = 1.0
        while !player.isFinished, player.time < 20 {
            player.advance(1.0 / 60, cursor: CGPoint(x: 200 * sin(player.time * 2), y: 260))
            most = max(most, player.prints.count)
            for (i, a) in player.prints.enumerated() {
                if player.hasLeft { faintest = min(faintest, a.opacity) }
                for b in player.prints[..<i] {
                    XCTAssertGreaterThanOrEqual(hypot(a.pose.x - b.pose.x, a.pose.y - b.pose.y), 45)
                }
            }
        }
        XCTAssertGreaterThan(most, 1, "a moving cursor should leave a trail")
        XCTAssertLessThan(faintest, 0.05, "prints should fade, not vanish")
    }

    func testAHighFiveLeavesAPrint() {
        var player = player(.wave)
        while player.time < 1 { player.advance(1.0 / 60, cursor: CGPoint(x: 300, y: 400)) }
        player.poke(at: player.paws[0].body.pose.palm)
        // The paw waits on top of it for a while, for a cursor close by.
        while !player.hasLeft, player.time < 20 { player.advance(1.0 / 60, cursor: CGPoint(x: 60, y: 130)) }
        XCTAssertEqual(player.prints.count, 1)
        XCTAssertEqual(player.prints.first?.opacity ?? 0, 1, accuracy: 0.05, "it should not fade unseen")
    }
}
