import XCTest
@testable import CatPaw

/// All of the cat, on its way to bed, in bed, and out again.
final class NapTests: XCTestCase {
    private let away = CGPoint(x: 2000, y: -2000)

    private func cat(_ nap: Nap, isShort: Bool = false, seed: UInt64 = 1, until time: Double = 0) -> Napper {
        var cat = Napper(nap, isShort: isShort, seed: seed)
        pass(until: time, &cat)
        return cat
    }
    private func pass(until time: Double, cursor: CGPoint? = nil, _ cat: inout Napper) {
        while cat.time < time { cat.advance(1.0 / 60, cursor: cursor ?? away) }
    }
    private func asleep(_ nap: Nap) -> Napper { cat(nap, isShort: true, until: 9) }
    private func head(_ cat: Napper) -> CGPoint { CGPoint(Space.flat(cat.bones.head)) }

    // MARK: Going to bed

    func testItFallsAsleepAndSoonerWhenItKnowsTheWay() {
        for nap in Nap.allCases {
            var long = cat(nap), short = cat(nap, isShort: true)
            while !long.isAsleep, long.time < 60 { pass(until: long.time + 0.1, &long) }
            while !short.isAsleep, short.time < 60 { pass(until: short.time + 0.1, &short) }
            XCTAssertLessThan(long.time, 19, "\(nap)")
            XCTAssertLessThan(short.time, 6, "\(nap)")
            for var cat in [long, short] {
                pass(until: cat.time + 3, &cat)
                XCTAssertLessThan(max(cat.face.leftEye, cat.face.rightEye), 0.05, "\(nap)")
            }
        }
    }

    /// Whatever happens, nothing jumps from one picture to the next.
    func testNothingPops() {
        for nap in Nap.allCases {
            for (isShort, isQuick) in [(false, false), (true, true)] {
                var cat = cat(nap, isShort: isShort), before: [[SIMD2<Double>]] = [], worst = 0.0
                let bedtime = isShort ? 9.0 : 21
                while !cat.hasLeft, cat.time < 40 {
                    if cat.time >= bedtime { cat.leave(quickly: isQuick) }
                    pass(until: cat.time + 1.0 / 120, &cat)
                    let now = ([cat.bones.back(0.5), cat.bones.head] + cat.bones.spine + cat.feet.map(\.at) + cat.tail).map(Space.flat)
                    if before.count == 2 {
                        // A change of speed, that is. A leap is sudden for the back, and then a part goes with it, or stays
                        // where it was, or anything between those two.
                        let jerks = now.indices.map { now[$0] - before[1][$0] * 2 + before[0][$0] }
                        let leap = jerks[0], size = max(1e-9, (leap * leap).sum())
                        for jerk in jerks {
                            let own = jerk - leap * min(1, max(0, (jerk * leap).sum() / size))
                            worst = max(worst, (own * own).sum().squareRoot())
                        }
                    }
                    before = before.suffix(1) + [now]
                }
                XCTAssertTrue(cat.hasLeft)
                print("\(nap), short: \(isShort): \(worst)")
                XCTAssertLessThan(worst, 9, "\(nap), short: \(isShort)")
            }
        }
    }

    func testAPawOnTheFloorStaysThere() {
        for nap in Nap.allCases {
            var cat = cat(nap, until: 5), steps = 0
            while cat.time < 16 {
                let before = cat
                pass(until: cat.time + 1.0 / 60, &cat)
                for (was, now) in zip(before.feet, cat.feet) {
                    if now.isStepping, !was.isStepping { steps += 1 }
                    // Lying down they go where the body goes, and a kneading paw comes back a little beside where it was.
                    guard cat.posture[.isLoose] < 0.5, before.posture[.isLoose] < 0.5, cat.posture[.knead] < 0.01, !was.isStepping, !now.isStepping else { continue }
                    XCTAssertEqual(was.at.x, now.at.x, accuracy: 0.001, "\(nap) at \(cat.time)")
                    XCTAssertEqual(was.at.z, now.at.z, accuracy: 0.001, "\(nap) at \(cat.time)")
                }
            }
            XCTAssertGreaterThan(steps, nap == .roll ? 12 : 3, "it walks")
        }
    }

    func testTheSameSeedIsTheSameNap() {
        let a = cat(.roll, seed: 5, until: 25), b = cat(.roll, seed: 5, until: 25), c = cat(.roll, seed: 6, until: 25)
        XCTAssertEqual(a.tail, b.tail)
        XCTAssertEqual(a.face.flex.ears.left, b.face.flex.ears.left)
        XCTAssertNotEqual(a.face.flex.ears.left, c.face.flex.ears.left)
    }

    func testNeverTheSameThreeTimes() {
        var rng = SeededGenerator(seed: 2), naps: [Nap] = []
        for _ in 0..<200 { naps.append(.next(after: naps, using: &rng)) }
        for i in 2..<naps.count { XCTAssertFalse(naps[i] == naps[i - 1] && naps[i] == naps[i - 2]) }
        XCTAssertGreaterThan(naps.filter { $0 == .roll }.count, 100, "it has a favourite")
    }

    // MARK: Asleep

    /// Or it would draw at full speed all night.
    func testMostOfTheNightNothingHappens() {
        for nap in Nap.allCases {
            var cat = asleep(nap), resting = 0
            for _ in 0..<600 {
                pass(until: cat.time + 0.1, &cat)
                if cat.isResting { resting += 1 }
            }
            XCTAssertGreaterThan(resting, 360, "\(nap)")
        }
    }

    func testAClickOpensOneEye() {
        for nap in Nap.allCases {
            var cat = asleep(nap)
            XCTAssertTrue(cat.catchesClick(at: head(cat)))
            XCTAssertFalse(cat.catchesClick(at: CGPoint(x: 0, y: -300)))
            cat.poke(at: head(cat))
            pass(until: cat.time + 1, &cat)
            XCTAssertGreaterThan(cat.face.rightEye, 0.5)
            XCTAssertLessThan(cat.face.leftEye, 0.05)
            XCTAssertTrue(cat.isAsleep, "more or less")
            pass(until: cat.time + 5, &cat)
            XCTAssertLessThan(cat.face.rightEye, 0.05)
        }
    }

    func testASecondClickSendsItAway() {
        for nap in Nap.allCases {
            var cat = asleep(nap)
            cat.poke(at: head(cat))
            pass(until: cat.time + 0.2, &cat)
            XCTAssertTrue(cat.catchesClick(at: head(cat)), "the second one is for it too")
            cat.leave(quickly: true)
            pass(until: cat.time + 0.4, &cat)
            XCTAssertFalse(cat.catchesClick(at: head(cat)))
            XCTAssertGreaterThan(min(cat.face.leftEye, cat.face.rightEye), 0.7)
            pass(until: cat.time + 1.2, &cat)
            XCTAssertTrue(cat.hasLeft)
        }
    }

    func testBeforeItSleepsClicksAreNotForIt() {
        var cat = cat(.loaf, until: 8)
        XCTAssertFalse(cat.catchesClick(at: head(cat)))
        cat.poke(at: head(cat))
        XCTAssertEqual(cat.collectHappenings(), [])
    }

    func testItPurrsInItsSleep() {
        var cat = asleep(.roll)
        let end = cat.time + 3
        while cat.time < end { cat.advance(1.0 / 60, cursor: CGPoint(x: head(cat).x + 24 * sin(cat.time * 13), y: head(cat).y)) }
        XCTAssertTrue(cat.isPurring)
        XCTAssertGreaterThan(cat.face.flex.smile, 0.8)
        XCTAssertEqual(cat.collectHappenings(), [.petted], "once")
        pass(until: cat.time + 4, &cat)
        XCTAssertFalse(cat.isPurring)
        XCTAssertTrue(cat.isAsleep)
        XCTAssertLessThan(cat.face.flex.smile, 0.3)
    }

    func testWithReduceMotionItIsJustThere() {
        for nap in Nap.allCases {
            var cat = Napper(nap, seed: 1)
            cat.keepStill()
            XCTAssertTrue(cat.isAsleep)
            let time = cat.time
            cat.advance(1, cursor: head(cat))
            XCTAssertEqual(cat.time, time)
            XCTAssertFalse(cat.catchesClick(at: head(cat)))
        }
    }

    // MARK: Getting up

    func testInAHurryItIsGoneInASecondAndAHalf() {
        for nap in Nap.allCases {
            for (isQuick, limit) in [(true, 1.5), (false, 3.2)] {
                // Asleep, or in the middle of going to bed.
                for start in [2.0, 9] {
                    var cat = cat(nap, isShort: true, until: start)
                    cat.leave(quickly: isQuick)
                    XCTAssertFalse(cat.isAsleep)
                    pass(until: start + limit, &cat)
                    XCTAssertTrue(cat.hasLeft)
                    XCTAssertLessThan(cat.posture[.y], -200, "all of it")
                    XCTAssertTrue(NapArtist.drawings(of: cat, Look(coat: .socks, style: .jelly), onCushion: true, in: .identity).isEmpty)
                }
            }
        }
    }

    // MARK: In a corner

    private let screen = CGRect(x: 1512, y: -200, width: 1920, height: 1080)

    func testAllOfItFitsInItsCorner() {
        for corner in Corner.allCases {
            for (i, nap) in Nap.allCases.enumerated() {
                let hasCushion = (corner == .left) == (i == 0), floor = NapArtist.floor(onCushion: hasCushion)
                let place = corner.place(on: screen, besides: screen, scale: 1, floor: floor, onCushion: hasCushion)
                XCTAssertTrue(screen.contains(place.frame))
                XCTAssertEqual(place.frame.minY, screen.minY, "on the edge of the screen")
                var cat = cat(nap), box = CGRect.null
                let look = Look(coat: .siamese, style: .jelly, costume: .santa), transform = CGAffineTransform(translationX: place.origin.x, y: place.origin.y)
                while cat.time < 26 {
                    pass(until: cat.time + 0.15, &cat)
                    for drawing in NapArtist.drawings(of: cat, look, onCushion: hasCushion, in: transform) {
                        // What isn't clipped is all there is to see.
                        for shape in drawing.clip.map({ [$0] }) ?? drawing.shapes.map(\.path) where !shape.isEmpty { box = box.union(shape.boundingBoxOfPath) }
                    }
                }
                XCTAssertTrue(box.minX.isFinite && box.maxY.isFinite)
                XCTAssertGreaterThan(box.minX, 0, "\(nap), \(corner)")
                XCTAssertLessThan(box.maxX, place.frame.width, "\(nap), \(corner)")
                XCTAssertGreaterThan(box.minY, 0, "\(nap), \(corner)")
            }
        }
    }

    func testItStaysClearOfADockAtTheSide() {
        let visible = CGRect(x: screen.minX + 80, y: screen.minY, width: screen.width - 80, height: screen.height - 25)
        for hasCushion in [false, true] {
            func floor(_ corner: Corner, _ visible: CGRect) -> CGFloat {
                let place = corner.place(on: screen, besides: visible, scale: 0.65, floor: 25, onCushion: hasCushion)
                return place.frame.minX + place.origin.x
            }
            XCTAssertEqual(floor(.left, visible), floor(.left, screen) + 80, accuracy: 0.01)
            XCTAssertEqual(floor(.right, visible), floor(.right, screen), accuracy: 0.01)
        }
    }

    // MARK: Its outline

    func testAHeapOfDiscsHasOneOutline() {
        func area(_ ring: Ring) -> Double { zip(ring, ring.dropFirst() + ring.prefix(1)).map { $0.x * $1.y - $1.x * $0.y }.reduce(0, +) / 2 }
        func heap(_ discs: [(Double, Double, Double)], squash: Double = 1) -> [Double] {
            var heap = Heap(squash: squash)
            for (x, y, r) in discs { heap.add(SIMD2(x, y), r) }
            return heap.outline().map(area)
        }
        XCTAssertEqual(heap([(0, 0, 10)])[0], 314.16, accuracy: 2)
        XCTAssertEqual(heap([(0, 0, 10)], squash: 0.5)[0], 157.08, accuracy: 1)
        XCTAssertEqual(heap([(0, 0, 10), (2, 0, 4), (0, 0, 10)]).count, 1, "what is inside, or there twice, doesn't show")
        XCTAssertEqual(heap([(0, 0, 10), (50, 0, 10)]).count, 2)
        // Two circles through each other's middle
        XCTAssertEqual(heap([(0, 0, 10), (10, 0, 10)])[0], 628.32 - 122.84, accuracy: 3)
        // Around in a circle, with nothing in the middle
        let ring = (0..<12).map { i in (40 * cos(Double(i) * .pi / 6), 40 * sin(Double(i) * .pi / 6), 14.0) }
        let areas = heap(ring).sorted()
        XCTAssertEqual(areas.count, 2)
        XCTAssertLessThan(areas[0], 0, "a hole goes around the other way")
    }
}
