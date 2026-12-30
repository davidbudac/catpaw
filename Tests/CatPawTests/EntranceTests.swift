import XCTest
@testable import CatPaw

/// Everything comes out of hiding and goes back into it, from every edge that
/// makes a difference. In several classes, so that they can run side by side.
final class EntranceTests: XCTestCase {
    func testTricks() { check(Act.tricks) }
    func testTheTiger() { check([.face(.roaring), .hunt, .move(.bap), .move(.chase)], coat: .tiger) }
}

final class FaceEntranceTests: XCTestCase {
    func testTheFirstMoods() { check(FaceMood.allCases.prefix(4).map(Act.face)) }
}

final class OtherFaceEntranceTests: XCTestCase {
    func testTheOtherMoods() { check(FaceMood.allCases.dropFirst(4).map(Act.face)) }
}

final class ToyEntranceTests: XCTestCase {
    func testToysAndGifts() { check(Act.toys + [.gift(.feather), .theft(.feather)]) }
}

final class MouseEntranceTests: XCTestCase {
    func testTheMouse() { check([.gift(.mouse), .theft(.mouse)]) }
}

private extension XCTestCase {
    func check(_ acts: [Act], coat: Coat = .calico) {
        let room = CGRect(x: -700, y: 0, width: 1400, height: 850)
        for act in acts {
            // Some things know which way is up.
            let isUpright = switch act {
            case .face, .treat, .gift, .theft, .hunt, .wash, .tuck: true
            default: false
            }
            // The laser is a light, the fish and the loot fall from above, and the mouse was here first.
            let leavesPrints = act == .treat || act == .hunt
            let isHiddenAtFirst = switch act {
            case .laser, .treat, .theft, .tuck: false
            default: true
            }
            for edge in isUpright ? Edge.allCases : [.top] {
                for temperament in Temperament.allCases {
                    var rng = SeededGenerator(seed: 2)
                    var visitor = act.visitor(from: edge, in: room, toward: CGPoint(x: 60, y: 240), temperament: temperament, using: &rng)
                    if isHiddenAtFirst {
                        for costume in Costume.allCases + [nil] {
                            XCTAssertLessThanOrEqual(depth(of: visitor, costume, coat), 0.5, "\(act) \(edge) starts in view")
                        }
                    }
                    var last = 0.0, deepest = 0.0
                    while !visitor.hasLeft, visitor.time < 60 {
                        last = depth(of: visitor, .witch, coat, withPrints: !leavesPrints)
                        deepest = max(deepest, last)
                        visitor.advance(1.0 / 60, cursor: CGPoint(x: 400, y: 500))
                    }
                    XCTAssertTrue(visitor.hasLeft, "\(act) \(edge) \(temperament) never left")
                    XCTAssertGreaterThan(deepest, 20, "\(act) never showed")
                    if case .move = act { continue }    // covered by MotionTests
                    if act == .hunt { continue }        // leaves like any other paw
                    if act != .laser { XCTAssertLessThan(last, 6, "\(act) \(edge) \(temperament) popped out of view") }
                }
            }
        }
    }

    /// How far into the screen the furthest part of it is.
    /// Prints lie flat, and are meant to stay a little longer.
    func depth(of visitor: any Visitor, _ costume: Costume?, _ coat: Coat, withPrints: Bool = true) -> Double {
        visitor.drawings(Look(coat: coat, style: .jelly, costume: costume), in: .identity)
            .filter { withPrints || $0.lift != nil }.flatMap(\.shapes)
            .map(\.path.boundingBoxOfPath).filter { !$0.isNull }.map { Double($0.maxY) }.max() ?? 0
    }
}
