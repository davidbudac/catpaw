import XCTest
@testable import CatPaw

extension CGPath {
    /// Whiskers are thinner than the bezel's own shadow, whichever way they point.
    var isHair: Bool {
        var area = 0.0, start = CGPoint.zero, last = CGPoint.zero
        applyWithBlock { element in
            let e = element.pointee
            func go(to p: CGPoint) { area += last.x * p.y - p.x * last.y; last = p }
            switch e.type {
            case .moveToPoint: start = e.points[0]; last = start
            case .addLineToPoint: go(to: e.points[0])
            case .addQuadCurveToPoint: go(to: e.points[1])
            case .addCurveToPoint: go(to: e.points[2])
            default: go(to: start)
            }
        }
        let box = boundingBoxOfPath
        return abs(area) / 2 < 2 * hypot(box.width, box.height)
    }
}

/// What the head does by itself, on top of its pose.
final class FaceFlexTests: XCTestCase {
    private func face(_ mood: FaceMood = .curious, seed: UInt64 = 1) -> FacePlayer {
        var rng = SeededGenerator(seed: seed)
        return FacePlayer(mood, edge: .top, temperament: .feline, using: &rng)
    }

    private func still(turn: CGPoint = .zero, press: Double = 0) -> FaceFlex {
        var flex = FaceFlex()
        flex.turn = turn
        flex.press = press
        return flex
    }

    func testTheHeadTurnsAfterTheEyes() {
        for sign in [-1.0, 1] {
            var player = face(), looked: Double?, turned: Double?
            while player.time < 3.4 {
                let isOver = player.time > 2.2
                player.advance(1.0 / 60, cursor: CGPoint(x: (isOver ? 300 : -300) * sign, y: 100))
                guard isOver else { continue }
                if looked == nil, player.pose.gaze.x * sign > 0.7 { looked = player.time }
                if turned == nil, player.flex.turn.x * sign > 0.7 { turned = player.time }
            }
            XCTAssertNotNil(looked)
            XCTAssertGreaterThan(turned ?? 0, looked ?? 9, "the eyes go first")
        }
    }

    func testEarsStayBehindSwingAndSettle() {
        var flex = FaceFlex()
        func move(_ seconds: Double, speed: Double, _ body: () -> Void) {
            for _ in 0..<Int(seconds * 480) {
                flex.step(1.0 / 480, gaze: .zero, press: 0, isContent: false, speed: CGPoint(x: 0, y: speed), spin: 0, isIdle: false)
                body()
            }
        }
        move(0.3, speed: 500) {}
        XCTAssertLessThan(flex.ears.left, -0.2, "down it goes, and the tips come after")
        XCTAssertGreaterThan(flex.whiskers.y, 0.5)
        var outward = 0.0
        move(1.5, speed: 0) { outward = max(outward, flex.ears.left) }
        XCTAssertGreaterThan(outward, 0.05, "past where they belong")
        XCTAssertEqual(flex.ears.left, 0, accuracy: 0.01)
        XCTAssertEqual(flex.whiskers.y, 0, accuracy: 0.01)
    }

    func testEarsFlickByThemselvesButNotWhenFlat() {
        func flicks(_ isIdle: Bool) -> Double {
            var flex = FaceFlex(seed: 3), most = 0.0
            for _ in 0..<(480 * 12) {
                flex.step(1.0 / 480, gaze: .zero, press: 0, isContent: false, speed: .zero, spin: 0, isIdle: isIdle)
                most = max(most, flex.ears.left, flex.ears.right)
            }
            return most
        }
        XCTAssertGreaterThan(flicks(true), 0.2)
        XCTAssertEqual(flicks(false), 0)
    }

    /// With Reduce Motion on, whichever act the face is in.
    func testItCanKeepStill() {
        var player = face()
        player.keepStill()
        while player.time < 1.6 { player.advance(1.0 / 60, cursor: CGPoint(x: 0, y: 26)) }
        var most = 0.0
        while player.time < 4.5 {
            player.advance(1.0 / 60, cursor: CGPoint(x: 0, y: 26))
            most = max(most, abs(player.flex.breath), abs(player.flex.nose))
        }
        XCTAssertEqual(most, 0)
        XCTAssertGreaterThan(abs(player.flex.whiskers.x), 0, "but it still follows")
    }

    func testACheekGivesWayToAHand() {
        let cheek = CGPoint(x: 74, y: 26)
        XCTAssertLessThan(FaceArtist.skin(cheek, still(press: 1)).x, 66)
        XCTAssertGreaterThan(FaceArtist.skin(cheek, still(press: -1)).x, 74, "the other one bulges")
    }

    /// Fur can be pushed around, but not folded over itself.
    func testSkinNeverFolds() {
        for x in [-1.0, 0, 1] { for y in [-1.0, 1] { for press in [-1.0, 0, 1] {
            var flex = still(turn: CGPoint(x: x, y: y), press: press)
            (flex.smile, flex.cheeks) = (1, -y)
            for i in -45..<45 { for j in -32..<32 {
                let p = CGPoint(x: Double(i) * 2, y: Double(j) * 2), at = FaceArtist.skin(p, flex)
                let right = FaceArtist.skin(CGPoint(x: p.x + 2, y: p.y), flex), below = FaceArtist.skin(CGPoint(x: p.x, y: p.y + 2), flex)
                let area = (right.x - at.x) * (below.y - at.y) - (right.y - at.y) * (below.x - at.x)
                XCTAssertGreaterThan(area, 0.4, "\(p) turned \(x) \(y), pressed \(press)")
            } }
        } } }
    }

    func testCuttingACurveDoesNotChangeIt() {
        let path = CGMutablePath()
        path.addEllipse(in: CGRect(x: -70, y: -40, width: 140, height: 90))
        path.addQuadCurve(to: CGPoint(x: 90, y: 60), control: CGPoint(x: 100, y: -30))
        path.closeSubpath()
        let same = bent(path) { $0 }
        for x in stride(from: -80.0, to: 110, by: 3) { for y in stride(from: -50.0, to: 70, by: 3) {
            XCTAssertEqual(path.contains(CGPoint(x: x, y: y)), same.contains(CGPoint(x: x, y: y)), "\(x) \(y)")
        } }
    }

    func testLidsMeetTheWayItFeels() {
        for side in [CGFloat(-1), 1] {
            let blink = Lids(open: 0, content: 0, side: side), smile = Lids(open: 0, content: 1, side: side)
            XCTAssertGreaterThan(blink.upper(0)!, blink.upper(12)!, "hangs")
            XCTAssertLessThan(smile.upper(0)!, smile.upper(12)!, "arches")
            for open in stride(from: 0.0, through: 1.3, by: 0.1) { for content in [0.0, 0.5, 1] { for x in stride(from: -14.0, through: 14, by: 1) {
                let lids = Lids(open: open, content: content, side: side)
                XCTAssertLessThanOrEqual(lids.upper(x)!, lids.lower(x)! + 0.001)
            } } }
        }
    }

    /// With the head turned the nose is somewhere else, and still a nose.
    func testATurnedNoseCanBeBooped() {
        var player = face()
        while player.time < 2.6 { player.advance(1.0 / 60, cursor: CGPoint(x: 400, y: 100)) }
        XCTAssertGreaterThan(player.flex.turn.x, 0.7)
        player.poke(at: CGPoint(x: 26, y: 20).applying(player.headTransform))
        XCTAssertEqual(player.collectHappenings(), [.noseBoop])
        player.advance(0.05, cursor: .zero)
        XCTAssertLessThan(player.flex.nose, -0.2, "squashed")
    }

    /// Lag is greatest on the way in and out, just where there is least room.
    func testNoMoodShowsBesideTheNotch() {
        for mood in FaceMood.allCases {
            var rng = SeededGenerator(seed: 5), widest = 0.0
            var player = FacePlayer(mood, edge: .top, temperament: .toon, using: &rng)
            while !player.hasLeft, player.time < 20 {
                player.advance(1.0 / 60, cursor: CGPoint(x: 60 - 900 * (player.time > 2 ? 1 : 0), y: 240))
                for shape in player.drawings(Look(coat: .ginger, style: .fluffy, costume: .santa), in: .identity).flatMap(\.shapes) {
                    let box = shape.path.boundingBoxOfPath
                    guard !box.isNull, box.minY < 0, box.maxY > 0, max(-box.minX, box.maxX) > widest, !shape.path.isHair else { continue }
                    let slice = shape.path.intersection(CGPath(rect: CGRect(x: -300, y: 0, width: 600, height: 1), transform: nil)).boundingBoxOfPath
                    if !slice.isNull { widest = max(widest, -slice.minX, slice.maxX) }
                }
            }
            XCTAssertLessThanOrEqual(widest, Act.face(mood).halfWidth!, "\(mood)")
        }
    }
}
