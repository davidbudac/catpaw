import XCTest
@testable import CatPaw

/// A cat loses interest quickly, and its legs are only so long. In two
/// classes, so that they can run side by side.
final class RestraintTests: XCTestCase {
    func testTheCat() { check(Array(Set(Act.tricks + FaceMood.allCases.map(Act.face))), limit: 9.5) }
}

final class ToyRestraintTests: XCTestCase {
    func testToysAndGifts() {
        check([.treat, .laser], limit: 8)
        // Longer when it is being watched.
        check([.theft(.key)], limit: 9.5)
        check([.yarn, .gift(.key)], limit: 13)
    }
}

private extension XCTestCase {
    func check(_ acts: [Act], limit: Double) {
        let room = CGRect(x: -1000, y: 0, width: 2000, height: 1300), look = Look(coat: .ginger, style: .jelly)
        for act in acts {
            var longest = 0.0, furthest = 0.0
            for seed in 1...6 as ClosedRange<UInt64> {
                for cursor in [CGPoint(x: 60, y: 200), CGPoint(x: 500, y: 700)] {
                    var rng = SeededGenerator(seed: seed), frame = 0
                    var visitor = act.visitor(from: .top, in: room, toward: cursor, temperament: .feline, using: &rng)
                    while !visitor.hasLeft, visitor.time < 60 {
                        visitor.advance(1.0 / 60, cursor: cursor)
                        frame += 1
                        // The paw, or all of the cat there is, comes after its toys.
                        guard frame.isMultiple(of: 6), act != .laser,
                              let cat = visitor.drawings(look, in: .identity).last(where: { $0.lift != nil }) else { continue }
                        for box in cat.shapes.map(\.path.boundingBoxOfPath) where !box.isNull && box.maxY > 0 {
                            furthest = max(furthest, hypot(max(abs(box.minX), abs(box.maxX)), box.maxY))
                        }
                    }
                    longest = max(longest, visitor.time)
                }
            }
            print("\(act): \(String(format: "%.1f", longest)) s, \(Int(furthest)) units")
            XCTAssertLessThan(longest, limit, "\(act) overstays")
            XCTAssertLessThan(furthest, 310, "\(act) reaches too far")
        }
    }
}
