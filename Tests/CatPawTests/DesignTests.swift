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
