import XCTest
@testable import CatPaw

final class MannersTests: XCTestCase {
    private let away = CGPoint(x: 400, y: 500)
    private let near = CGPoint(x: -70, y: 200)

    private func hunt(_ edge: Edge = .top) -> HuntPlayer {
        var rng = SeededGenerator(seed: 1)
        return HuntPlayer(edge: edge, temperament: .feline, using: &rng)
    }

    private func wash(_ edge: Edge = .top) -> WashPlayer {
        var rng = SeededGenerator(seed: 1)
        return WashPlayer(edge: edge, temperament: .feline, using: &rng)
    }

    func testAnAttackLandsWhereverTheCursorHasGone() {
        for edge in Edge.allCases {
            var player = hunt(edge)
            while !player.face.hasLeft { player.advance(1.0 / 60, cursor: away) }
            var closest = Double.infinity
            while !player.isFinished, player.time < 20 {
                player.advance(1.0 / 60, cursor: near)
                let toes = player.paw.paws[0].toes
                if player.paw.paws[0].body.pose.lift < 0.15 { closest = min(closest, hypot(toes.x - near.x, toes.y - near.y)) }
            }
            XCTAssertLessThan(closest, 8, "\(edge)")
        }
    }

    func testItDoesNotKeepPreyWaiting() {
        func start(_ cursor: CGPoint) -> Double {
            var player = hunt()
            while !player.face.hasLeft, player.time < 20 { player.advance(1.0 / 60, cursor: cursor) }
            return player.time
        }
        XCTAssertEqual(start(CGPoint(x: 40, y: 110)), start(away), accuracy: 0.05)
    }

    func testPettingCallsTheAttackOff() {
        var player = hunt()
        while player.time < 3 {
            player.advance(1.0 / 60, cursor: CGPoint(x: 24 * sin(player.time * 13), y: 20).applying(player.face.headTransform))
        }
        XCTAssertTrue(player.isPurring)
        XCTAssertEqual(player.collectHappenings(), [.petted])
        while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertTrue(player.isFinished)
        XCTAssertEqual(player.paw.time, 0, "it forgot what it came for")
    }

    func testAChasedAwayCatDoesNotAttack() {
        var player = hunt()
        while player.time < 1.2 { player.advance(1.0 / 60, cursor: away) }
        player.poke(at: CGPoint(x: 40, y: 0).applying(player.face.headTransform))
        while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertLessThan(player.time, 2.2)
        XCTAssertEqual(player.paw.time, 0)
    }

    func testWashingStopsWhenTouched() {
        for edge in Edge.allCases {
            var player = wash(edge)
            while player.time < 2.2 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertGreaterThan(player.paw.body.pose.y, 0, "\(edge): its paw should be out")
            player.poke(at: CGPoint(x: 0, y: 22).applying(player.face.headTransform))
            XCTAssertEqual(player.collectHappenings(), [.noseBoop])
            while player.time < 3.4 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertTrue(player.paw.isFinished, "\(edge): it should have put its paw away")
            XCTAssertFalse(player.hasLeft)
            while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertLessThan(player.time, 6)
        }
    }

    /// With a paw or a wiggle added, a face must still fit the notch.
    func testNothingShowsBesideTheNotch() {
        for act in [Act.hunt, .wash, .face(.sneezy)] {
            for seed in 1...4 as ClosedRange<UInt64> {
                var rng = SeededGenerator(seed: seed), widest = 0.0
                var visitor = act.visitor(from: .top, in: CGRect(x: -700, y: 0, width: 1400, height: 850), toward: away, temperament: .toon, using: &rng)
                while !visitor.hasLeft, visitor.time < 20 {
                    visitor.advance(1.0 / 30, cursor: near)
                    for shape in visitor.drawings(Look(coat: .ginger, style: .fluffy, costume: .santa), in: .identity).flatMap(\.shapes) {
                        let box = shape.path.boundingBoxOfPath
                        // Whiskers are thinner than the bezel's own shadow.
                        guard !box.isNull, box.minY < 0, box.maxY > 0, box.height > 14 else { continue }
                        let slice = shape.path.intersection(CGPath(rect: CGRect(x: -300, y: 0, width: 600, height: 1), transform: nil))
                        if !slice.isEmpty { widest = max(widest, -slice.boundingBoxOfPath.minX, slice.boundingBoxOfPath.maxX) }
                    }
                }
                XCTAssertLessThanOrEqual(widest, act.halfWidth!, "\(act) \(seed)")
            }
        }
    }

    func testItSneezesOnce() {
        var rng = SeededGenerator(seed: 1), sneezes = 0, wasSneezing = false
        var player = FacePlayer(.sneezy, edge: .top, temperament: .feline, using: &rng)
        while !player.isFinished, player.time < 20 {
            player.advance(1.0 / 60, cursor: away)
            let isSneezing = player.sneeze.map { $0 < 0.1 } ?? false
            if isSneezing, !wasSneezing { sneezes += 1 }
            wasSneezing = isSneezing
        }
        XCTAssertEqual(sneezes, 1)
    }

    func testItWatchesYouWhenItCannotReachYou() {
        func share(_ wanted: Act, of pool: [Move], isCalm: Bool = false) -> Double {
            var rng = SeededGenerator(seed: 4), last: Act?, hits = 0.0
            for _ in 0..<2000 {
                last = .reaction(after: last, from: pool, isCalm: isCalm, using: &rng)
                if last == wanted { hits += 1 }
            }
            return hits / 2000
        }
        XCTAssertGreaterThan(share(.face(.curious), of: Move.outOfReach), 1.7 * share(.face(.curious), of: Move.allCases))
        XCTAssertEqual(share(.hunt, of: Move.outOfReach), 0, "no use pouncing from here")
        XCTAssertGreaterThan(share(.hunt, of: Move.allCases), 0.05)
        XCTAssertEqual(share(.hunt, of: Move.calm, isCalm: true), 0)
        XCTAssertLessThan(share(.face(.curious), of: Move.calm, isCalm: true), 0.2)
    }
}
