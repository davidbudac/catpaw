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

    func testTheWashingArmIsPulledInWithoutAnyOfItSwingingOut() {
        let look = Look(coat: .ginger, style: .chubby, costume: .santa)
        for edge in Edge.allCases {
            // It lets a touch on the paw pass for a boop, and bolts from one on the head.
            for isOnPaw in [true, false] {
                var player = wash(edge), reach: CGFloat = 0
                func furthest() -> CGFloat {
                    let boxes = player.drawings(look, in: .identity).flatMap(\.shapes).map(\.path.boundingBoxOfPath)
                    return boxes.filter { !$0.isNull }.map(\.maxY).max() ?? 0
                }
                while player.time < 2.5 {
                    player.advance(1.0 / 60, cursor: away)
                    reach = max(reach, furthest())
                }
                player.poke(at: isOnPaw ? player.arm.palm.applying(player.armTransform) : CGPoint(x: 40, y: 0).applying(player.face.headTransform))
                XCTAssertEqual(player.collectHappenings().contains(.noseBoop), isOnPaw, "\(edge)")
                while !player.isFinished, player.time < 20 {
                    player.advance(1.0 / 60, cursor: away)
                    XCTAssertLessThan(furthest(), reach + 5, "\(edge) at \(player.time), \(isOnPaw ? "paw" : "head")")
                }
            }
        }
    }

    /// Clipping to nothing means not clipping, and then the sleeve is all over the face.
    func testNothingInFrontOfAWashingFaceIsClippedToNothing() {
        for costume in [nil, Costume.santa] {
            for coat in [Coat.ginger, .tiger] {
                var player = wash(.top)
                while !player.isFinished, player.time < 20 {
                    player.advance(1.0 / 60, cursor: away)
                    let clips = player.drawings(Look(coat: coat, style: .chubby, costume: costume), in: .identity).compactMap(\.clip)
                    XCTAssertFalse(clips.contains(where: \.isEmpty), "\(coat) at \(player.time)")
                }
            }
        }
    }

    func testWashingStopsWhenTouched() {
        for edge in Edge.allCases {
            var player = wash(edge)
            while player.time < 2.2 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertFalse(player.isArmAway, "\(edge): its paw should be out")
            player.poke(at: CGPoint(x: 0, y: 22).applying(player.face.headTransform))
            XCTAssertEqual(player.collectHappenings(), [.noseBoop])
            while player.time < 3.4 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertTrue(player.isArmAway, "\(edge): it should have put its paw away")
            XCTAssertFalse(player.hasLeft)
            while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertLessThan(player.time, 6)
        }
    }

    /// With a paw or a wiggle added, a face must still fit the notch.
    func testNothingShowsBesideTheNotch() {
        for act in [Act.hunt, .wash, .face(.sneezy), .face(.poofy), .chaseTail, .tuck, .move(.zoomies), .move(.grabby)] {
            for seed in 1...4 as ClosedRange<UInt64> {
                var rng = SeededGenerator(seed: seed), widest = 0.0
                var visitor = act.visitor(from: .top, in: CGRect(x: -700, y: 0, width: 1400, height: 850), toward: away, temperament: .toon, using: &rng)
                while !visitor.hasLeft, visitor.time < 20 {
                    visitor.advance(1.0 / 30, cursor: near)
                    for shape in visitor.drawings(Look(coat: .ginger, style: .fluffy, costume: .santa), in: .identity).flatMap(\.shapes) {
                        let box = shape.path.boundingBoxOfPath
                        guard !box.isNull, box.minY < 0, box.maxY > 0, max(-box.minX, box.maxX) > widest, !shape.path.isHair else { continue }
                        let slice = shape.path.intersection(CGPath(rect: CGRect(x: -300, y: 0, width: 600, height: 1), transform: nil))
                        if !slice.isEmpty { widest = max(widest, -slice.boundingBoxOfPath.minX, slice.boundingBoxOfPath.maxX) }
                    }
                }
                XCTAssertLessThanOrEqual(widest, act.halfWidth!, "\(act) \(seed)")
            }
        }
    }

    // MARK: Its own tail

    private func chaseTail(seed: UInt64 = 1, _ temperament: Temperament = .feline) -> ChaseTailPlayer {
        var rng = SeededGenerator(seed: seed)
        return ChaseTailPlayer(temperament: temperament, using: &rng)
    }

    func testItBatsAtItsTailUntilTheTailHasHadEnough() {
        for temperament in Temperament.allCases {
            for seed in 1...6 as ClosedRange<UInt64> {
                var player = chaseTail(seed: seed, temperament), hits = 0, pats = 0.0
                while !player.isFinished, player.time < 20 {
                    let tip = player.tip
                    player.advance(1.0 / 240, cursor: away)
                    if player.hits > hits {
                        hits = player.hits
                        let toes = player.paw.toes
                        XCTAssertLessThan(hypot(toes.x - tip.x, toes.y - tip.y), 34, "\(temperament) \(seed) misses")
                    }
                    if player.tail.hasLeft, !player.paw.isFinished { pats += 1.0 / 240 }
                }
                XCTAssertEqual(hits, 3, "\(temperament) \(seed)")
                XCTAssertGreaterThan(pats, 0.8, "it should wonder where it went")
                XCTAssertLessThan(player.time, 8)
                XCTAssertEqual(player.collectHappenings(), [], "it is allowed to do that itself")
            }
        }
    }

    func testItsTailCanStillBePulled() {
        for (moment, x) in [(1.0, -900.0), (2.2, 900), (3.2, -900)] {
            var player = chaseTail()
            while player.time < moment { player.advance(1.0 / 60, cursor: away) }
            let grip = CGPoint(x: player.tip.x, y: player.tip.y - 4)
            XCTAssertTrue(player.catchesClick(at: grip))
            player.poke(at: grip)
            player.poke(at: grip)
            XCTAssertEqual(player.collectHappenings(), [.tailPull])
            while player.time < moment + 1 {
                player.advance(1.0 / 60, cursor: CGPoint(x: x, y: 0))
                for shape in player.tail.drawings(Look(coat: .ginger, style: .jelly), in: .identity).flatMap(\.shapes) {
                    let slice = shape.path.intersection(CGPath(rect: CGRect(x: -300, y: 0, width: 600, height: 1), transform: nil))
                    guard !slice.isEmpty else { continue }
                    XCTAssertLessThanOrEqual(max(-slice.boundingBoxOfPath.minX, slice.boundingBoxOfPath.maxX) + 18, ChaseTailPlayer.halfWidth)
                }
            }
            XCTAssertTrue(player.paw.isFinished, "that was not the paw's idea")
            XCTAssertFalse(player.hasLeft, "someone is holding on to it")
            player.release()
            while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
            XCTAssertLessThan(player.time, moment + 2)
        }
    }

    func testAClickOnThePawEndsTheChase() {
        var player = chaseTail()
        while player.time < 4.8 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertTrue(player.tail.hasLeft)
        XCTAssertFalse(player.catchesClick(at: player.paw.toes))
        player.poke(at: player.paw.toes)
        while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertLessThan(player.time, 5.4)
        XCTAssertEqual(player.collectHappenings(), [])
    }

    func testGrabbyArmsStayUnderTheNotch() {
        for cursor in [CGPoint(x: -700, y: 420), CGPoint(x: 900, y: 0), CGPoint(x: 60, y: 700)] {
            for temperament in Temperament.allCases {
                var rng = SeededGenerator(seed: 1), widest = 0.0
                var player = PerformancePlayer(Choreography.perform(.grabby, using: &rng), temperament: temperament)
                while !player.isFinished, player.time < 20 {
                    player.advance(1.0 / 30, cursor: cursor)
                    for shape in player.drawings(Look(coat: .ginger, style: .fluffy, costume: .santa), in: .identity).flatMap(\.shapes) {
                        let slice = shape.path.intersection(CGPath(rect: CGRect(x: -400, y: 0, width: 800, height: 1), transform: nil))
                        if !slice.isEmpty { widest = max(widest, -slice.boundingBoxOfPath.minX, slice.boundingBoxOfPath.maxX) }
                    }
                }
                XCTAssertLessThanOrEqual(widest, Act.move(.grabby).halfWidth!, "\(cursor) \(temperament)")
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

    func testItsFurGoesOffAndLiesDownAgain() {
        var rng = SeededGenerator(seed: 1), before = 0.0, most = 0.0
        var player = FacePlayer(.poofy, edge: .top, temperament: .feline, using: &rng)
        while !player.hasLeft, player.time < 20 {
            player.advance(1.0 / 60, cursor: away)
            if player.sneeze == nil { before = max(before, player.flex.fluff) }
            most = max(most, player.flex.fluff)
        }
        XCTAssertEqual(before, 0, "well combed until it sneezes")
        XCTAssertGreaterThan(most, 1)
        XCTAssertLessThan(player.flex.fluff, 0.1)
    }

    func testAFrightDoesNotTakeTheLooseHairsWithIt() {
        var rng = SeededGenerator(seed: 1)
        var player = FacePlayer(.poofy, edge: .top, temperament: .feline, using: &rng)
        while player.sneeze == nil, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
        player.startle()
        while !player.hasLeft, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertFalse(player.isFinished)
        while !player.isFinished, player.time < 20 { player.advance(1.0 / 60, cursor: away) }
        XCTAssertGreaterThanOrEqual(player.sneeze ?? 0, FacePlayer.wispLifetime)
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
