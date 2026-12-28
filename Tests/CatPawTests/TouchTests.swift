import XCTest
@testable import CatPaw

final class TouchTests: XCTestCase {
    private func player(_ move: Move, seed: UInt64 = 1) -> PerformancePlayer {
        var rng = SeededGenerator(seed: seed)
        return PerformancePlayer(Choreography.perform(move, using: &rng), temperament: .feline)
    }

    private let away = CGPoint(x: 300, y: 400)

    /// A hand rubbing around the first paw, wherever it is.
    private func rub(_ player: PerformancePlayer) -> CGPoint {
        let paw = player.paws[0]
        return CGPoint(x: paw.shoulder + paw.body.pose.x + 20 * sin(player.time * 13), y: max(paw.body.pose.y, 5))
    }

    private func finish(_ player: inout PerformancePlayer, cursor: CGPoint, within limit: Double = 20) {
        while !player.isFinished, player.time < limit { player.advance(1.0 / 60, cursor: cursor) }
    }

    private func undisturbed(_ move: Move) -> Double {
        var player = player(move)
        finish(&player, cursor: away)
        return player.time
    }

    func testStaysWhileItIsPettedAndLeavesAfterwards() {
        for move in Move.allCases where move.enjoysCompany {
            for rate in [60.0, 120] {
                var player = player(move)
                while player.time < 8 {
                    player.advance(1 / rate, cursor: rub(player))
                    for paw in player.paws { XCTAssert((0.6...1.6).contains(paw.pose.squash)) }
                }
                XCTAssertFalse(player.isFinished, "\(move) left while being petted")
                XCTAssertGreaterThan(player.paws[0].body.pose.y, 50, "\(move)")
                finish(&player, cursor: away)
                XCTAssertLessThan(player.time, 11, "\(move) overstayed")
            }
        }
    }

    func testAPassingCursorIsNotPetting() {
        let usual = undisturbed(.wave)
        var player = player(.wave)
        while !player.isFinished, player.time < 20 {
            // Straight across the paw at an ordinary speed, one second in.
            player.advance(1.0 / 60, cursor: CGPoint(x: (player.time - 1) * 700, y: 84))
        }
        XCTAssertEqual(player.time, usual, accuracy: 0.05)
    }

    func testWaitsForACursorCloseByButNotForever() {
        let usual = undisturbed(.wave)
        var player = player(.wave)
        finish(&player, cursor: CGPoint(x: 60, y: 130))
        XCTAssertEqual(player.time, usual + 1.5, accuracy: 0.1)
    }

    func testBusyAndShyPawsIgnorePetting() {
        for move in [Move.chase, .boop, .peek, .zoomies] {
            var player = player(move)
            while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: rub(player)) }
            XCTAssertLessThan(player.time, 8, "\(move)")
        }
    }

    func testClickedWaveIsAHighFiveOnTheSpot() {
        var player = player(.wave)
        while player.time < 1 { player.advance(1.0 / 60, cursor: away) }
        let palm = player.paws[0].body.pose.palm
        let spot = CGPoint(x: palm.x + 10, y: palm.y + 12)
        player.poke(at: spot)
        player.poke(at: spot)    // a double-click is still one high five
        var closest = Double.infinity
        while player.time < 1.6 {
            player.advance(1.0 / 120, cursor: away)
            let pose = player.paws[0].body.pose
            if pose.lift < 0.15 { closest = min(closest, hypot(pose.x - spot.x, pose.y - spot.y)) }
        }
        XCTAssertLessThan(closest, 8)
        finish(&player, cursor: away)
        XCTAssertTrue(player.isFinished)
    }

    func testTooManyPokesEndTheVisitWhateverYouDoNext() {
        var player = player(.wave)
        while player.time < 1 { player.advance(1.0 / 60, cursor: away) }
        for _ in 0..<3 { player.poke(at: player.paws[0].body.pose.palm) }
        while !player.hasLeft, player.time < 20 {
            player.advance(1.0 / 60, cursor: rub(player))
            player.poke(at: player.paws[0].body.pose.palm)
        }
        XCTAssertLessThan(player.time, 2.6)
    }

    func testAnyOtherPawBoltsWhenClickedEvenWhileBasking() {
        var player = player(.knead)
        while player.time < 3 { player.advance(1.0 / 60, cursor: rub(player)) }
        player.poke(at: player.paws[0].body.pose.palm.applying(.init(translationX: player.paws[0].shoulder, y: 0)))
        finish(&player, cursor: away)
        XCTAssertLessThan(player.time, 3.8)
    }

    func testOnlyAWavingPawKeepsClicksToItself() {
        for move in Move.allCases {
            var player = player(move)
            XCTAssertFalse(player.catchesClick(at: CGPoint(x: 0, y: 5)), "\(move) isn't out yet")
            while player.time < 0.8 { player.advance(1.0 / 60, cursor: away) }
            let paw = player.paws[0]
            let palm = CGPoint(x: paw.shoulder + paw.body.pose.x, y: paw.body.pose.y)
            XCTAssertEqual(player.catchesClick(at: palm), move == .wave, "\(move)")
            XCTAssertFalse(player.catchesClick(at: CGPoint(x: palm.x + 60, y: palm.y)), "\(move)")
        }
    }

    func testStageWindowNeverTakesFocusOrBlocksClicksByDefault() {
        let window = StageWindow()
        XCTAssertTrue(window.ignoresMouseEvents)
        XCTAssertTrue(window.styleMask.contains(.nonactivatingPanel))
        XCTAssertFalse(window.canBecomeKey)
        XCTAssertFalse(window.hidesOnDeactivate)
    }
}
