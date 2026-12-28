import XCTest
@testable import CatPaw

final class PerchTests: XCTestCase {
    private let plain = Display(frame: CGRect(x: 0, y: 0, width: 3840, height: 1620))
    private let notched = Display(frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
                                  notch: CGRect(x: 663, y: 950, width: 186, height: 32))

    private func choose(_ cursor: CGPoint, _ displays: [Display], _ spot: HidingSpot = .automatic,
                        scale: CGFloat = 1, seed: UInt64 = 1) -> Perch {
        var rng = SeededGenerator(seed: seed)
        return Perch.choose(for: cursor, displays: displays, spot: spot, scale: scale, using: &rng)!
    }

    func testLocalAndGlobalAgree() {
        for edge in Edge.allCases {
            // A second screen, below and to the left of the first.
            let perch = Perch(edge: edge, origin: CGPoint(x: -400, y: -120), display: CGRect(x: -1000, y: -900, width: 1000, height: 780))
            for point in [CGPoint(x: -300, y: -300), CGPoint(x: -700, y: -121)] {
                let back = perch.global(perch.local(point))
                XCTAssertEqual(back.x, point.x, accuracy: 1e-9)
                XCTAssertEqual(back.y, point.y, accuracy: 1e-9)
            }
        }
    }

    func testComesFromNearestEdge() {
        XCTAssertEqual(choose(CGPoint(x: 1900, y: 1500), [plain]).edge, .top)
        XCTAssertEqual(choose(CGPoint(x: 1900, y: 100), [plain]).edge, .bottom)
        XCTAssertEqual(choose(CGPoint(x: 60, y: 800), [plain]).edge, .left)
        XCTAssertEqual(choose(CGPoint(x: 3700, y: 800), [plain]).edge, .right)
        XCTAssertEqual(choose(CGPoint(x: 1900, y: 100), [plain], .top).edge, .top)
    }

    func testComesFromTheNotchAndNeverShowsBesideIt() {
        for x in stride(from: CGFloat(300), to: 1300, by: 100) {
            let perch = choose(CGPoint(x: x, y: 500), [notched])
            XCTAssertEqual(perch.stageFrame(scale: 1).maxY, 950)
            XCTAssertEqual(perch.edge, .top)
            XCTAssertEqual(perch.origin.y, 950)
            XCTAssert((663 + 46...849 - 46).contains(perch.origin.x))
        }
        // A paw wider than the notch comes from its centre.
        XCTAssertEqual(choose(CGPoint(x: 700, y: 500), [notched], scale: 3).origin.x, 756)
        XCTAssertEqual(choose(CGPoint(x: 5, y: 400), [notched], .anyEdge).edge, .left)
    }

    func testLeavesTheNotchWhenItCannotReach() {
        let corner = CGPoint(x: 30, y: 60)
        let perch = choose(corner, [notched])
        XCTAssertNotEqual(perch.origin.y, 950)
        XCTAssertTrue(perch.reaches(corner, scale: 1))
        XCTAssertEqual(choose(corner, [notched], .top).origin.y, 950, "top only means top only")
    }

    func testReachesEverythingNearAnEdgeAndStaysHomeOtherwise() {
        for display in [notched, plain] {
            let frame = display.frame
            for x in stride(from: CGFloat(20), to: frame.width, by: 90) {
                for y in stride(from: CGFloat(20), to: frame.height, by: 90) {
                    let cursor = CGPoint(x: x, y: y), perch = choose(cursor, [display], scale: 1.15)
                    let nearest = min(x, y, frame.width - x, frame.height - y)
                    if nearest < 250 { XCTAssertTrue(perch.reaches(cursor, scale: 1.15), "\(cursor)") }
                    // From the middle of a laptop's screen, only the notch will do.
                    if display.notch != nil, !perch.reaches(cursor, scale: 1.15) { XCTAssertNotNil(perch.notch, "\(cursor)") }
                }
            }
        }
        XCTAssertFalse(choose(CGPoint(x: 1900, y: 800), [plain]).reaches(CGPoint(x: 1900, y: 800), scale: 1.15))
    }

    private func idle(_ cursor: CGPoint, _ displays: [Display], _ spot: HidingSpot, seed: UInt64 = 1) -> Perch {
        var rng = SeededGenerator(seed: seed)
        return Perch.idle(near: cursor, displays: displays, spot: spot, scale: 1, using: &rng)!
    }

    func testUnpromptedVisitsRespectTheHidingSpot() {
        let low = CGPoint(x: 700, y: 60)
        XCTAssertEqual(idle(low, [plain], .automatic).edge, .bottom)
        XCTAssertEqual(idle(low, [plain], .top).edge, .top)
        XCTAssertEqual(idle(low, [notched], .automatic).origin, CGPoint(x: 756, y: 950))
        XCTAssertEqual(idle(low, [notched], .top).origin, CGPoint(x: 756, y: 950))
        XCTAssertEqual(idle(low, [notched], .anyEdge).edge, .bottom)
    }

    func testUnpromptedVisitsAvoidSharedEdges() {
        let below = Display(frame: CGRect(x: 0, y: -1080, width: 3840, height: 1080))
        for seed in 1...20 as ClosedRange<UInt64> {
            XCTAssertNotEqual(idle(CGPoint(x: 1900, y: 60), [plain, below], .anyEdge, seed: seed).edge, .bottom)
        }
    }

    func testAvoidsEdgeSharedWithAnotherDisplay() {
        let right = Display(frame: CGRect(x: 3840, y: 0, width: 1920, height: 1080))
        XCTAssertNotEqual(choose(CGPoint(x: 3800, y: 800), [plain, right]).edge, .right)
        // Above the neighbour's top there is a real bezel again.
        XCTAssertEqual(choose(CGPoint(x: 3800, y: 1300), [plain, right]).edge, .right)
    }

    func testUsesDisplayUnderCursorEvenWithNegativeOrigin() {
        let left = Display(frame: CGRect(x: -1920, y: 200, width: 1920, height: 1080))
        let perch = choose(CGPoint(x: -1000, y: 1200), [plain, left])
        XCTAssertEqual(perch.display, left.frame)
        XCTAssertEqual(perch.origin.y, 1280)
    }

    func testLocalFramePointsIntoTheScreenFromEveryEdge() {
        for cursor in [CGPoint(x: 1900, y: 1500), CGPoint(x: 1900, y: 100), CGPoint(x: 60, y: 800), CGPoint(x: 3700, y: 800)] {
            let perch = choose(cursor, [plain])
            let local = perch.local(cursor)
            XCTAssertGreaterThan(local.y, 0)
            XCTAssertLessThanOrEqual(abs(local.x), 150.001)

            // Drawing must put the local point back under the cursor.
            let frame = perch.stageFrame(scale: 1.5)
            XCTAssert(plain.frame.contains(frame))
            let drawn = CGPoint(x: local.x / 1.5, y: local.y / 1.5).applying(perch.transform(into: frame, scale: 1.5))
            XCTAssertEqual(drawn.x + frame.minX, cursor.x, accuracy: 0.001)
            XCTAssertEqual(frame.maxY - drawn.y, cursor.y, accuracy: 0.001)
        }
    }
}
