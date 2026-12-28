import XCTest
@testable import CatPaw

final class DesignTests: XCTestCase {
    func testHiddenPawIsOffStage() {
        for kind in Design.Kind.allCases {
            let pose = Pose(y: Pose.hiddenDepth, splay: 1, lift: 1.2)
            for shape in Design(kind: kind).paw(for: pose, shoulder: 0, transform: .identity) {
                XCTAssertLessThanOrEqual(shape.path.boundingBoxOfPath.maxY, 0, "\(kind)")
            }
        }
    }

    /// Gifts are slid along under the toes, so the beans must not show.
    func testGiftsArePushedWithThePalmDown() {
        for kind in Design.Kind.allCases where kind != .doodle {    // always seen from the back
            let pose = Pose(y: 120), design = Design(kind: kind)
            func look(_ shapes: [PawShape]) -> [String] { shapes.map { "\($0.path.boundingBoxOfPath) \($0.tint) \($0.picture.map { ObjectIdentifier($0.image).hashValue } ?? 0)" } }
            let back = look(design.paw(for: pose, shoulder: 0, palmDown: true, transform: .identity))
            XCTAssertNotEqual(back, look(design.paw(for: pose, shoulder: 0, transform: .identity)), "\(kind)")
            var rng = SeededGenerator(seed: 1)
            var gift = GiftPlayer(.key, edge: .top, temperament: .feline, using: &rng)
            while gift.time < 1 { gift.advance(1.0 / 60, cursor: .zero) }
            let paw = gift.drawings(Look(coat: .ginger, style: .jelly, design: design), in: .identity).last!
            XCTAssertEqual(look(paw.shapes), look(design.paw(for: gift.paw.pose, shoulder: 0, palmDown: true, transform: .identity)), "\(kind)")
        }
    }

    /// Drawn on every refresh of the display, up to 120 times a second.
    func testDrawingIsQuick() {
        for kind in Design.Kind.allCases {
            let design = Design(kind: kind), pose = Pose(x: 40, y: 260, wrist: 0.3, bow: 0.4, splay: 0.6, claws: 1)
            let head = HeadPose(face: FacePose(open: 1), yawn: 1, hangs: true)
            var shapes = 0
            let start = Date()
            for _ in 0..<50 { shapes = design.paw(for: pose, shoulder: 0, transform: .identity).count + design.face(for: head, transform: .identity).count }
            let ms = Date().timeIntervalSince(start) / 50 * 1000
            print("\(kind): \(shapes) shapes, \(String(format: "%.2f", ms)) ms")
            XCTAssertLessThan(ms, 30, "\(kind)")
        }
    }
}
