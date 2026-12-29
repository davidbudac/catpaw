import XCTest
@testable import CatPaw

final class ArtTests: XCTestCase {
    /// The old art had see-through crescents around every toe bean.
    func testPawHasNoHoles() throws {
        let size = CGSize(width: 260, height: 300)
        // One plain coat and one with a mitten cover every way of drawing the limb.
        for (coat, style) in PawStyle.allCases.flatMap({ [(Coat.ginger, $0), (.tuxedo, $0), (.tiger, $0)] }) {
            for (wrist, splay) in [(0.0, -1.0), (0.4, 0.0), (-0.4, 1.0), (0.2, 1.3)] {
                let pose = Pose(x: 20, y: 180, wrist: wrist, bow: 0.5, splay: splay)
                for (palmDown, curl) in [(false, 0.0), (true, 0), (true, 0.5), (true, 1)] {
                    let image = PawRenderer.image(size: size, pixelScale: 1) { context in
                        PawRenderer.draw(PawArtist.shapes(for: pose, coat: coat, style: style, palmDown: palmDown, curl: curl,
                                                          transform: .init(translationX: 130, y: 0)),
                                         in: context, shadow: false)
                    }
                    XCTAssertEqual(try enclosedTransparentPixels(image), 0,
                                   "\(coat) \(style) wrist \(wrist) splay \(splay) palm down \(palmDown) curl \(curl)")
                }
            }
        }
    }

    func testHiddenPawIsOffStage() {
        for style in PawStyle.allCases {
            let pose = Pose(y: Pose.hiddenDepth, splay: 1, lift: 1.2)
            for shape in PawArtist.shapes(for: pose, coat: .tuxedo, style: style, transform: .identity) {
                XCTAssertLessThanOrEqual(shape.path.boundingBoxOfPath.maxY, 0, "\(style)")
            }
        }
    }

    /// Every visit from start to finish, also while next to nothing is out.
    func testEveryVisitCanBeDrawn() {
        let acts = Act.tricks + Act.toys + [.gift(.key), .theft(.key)], coats: [Coat] = [.socks, .tuxedo, .calico, .siamese]
        for (i, act) in acts.enumerated() {
            var rng = SeededGenerator(seed: 3), edge = Edge.allCases[i % 4]
            if act == .tail { edge = .top }
            let look = Look(coat: coats[i % 4], style: PawStyle.allCases[i / 4 % 4], costume: i.isMultiple(of: 3) ? .santa : nil)
            var visitor = act.visitor(from: edge, in: CGRect(x: -400, y: 0, width: 800, height: 600), toward: CGPoint(x: 60, y: 200), temperament: .feline, using: &rng)
            while !visitor.isFinished, visitor.time < 20 {
                for shape in visitor.drawings(look, in: CGAffineTransform(rotationAngle: edge.angle)).flatMap(\.shapes) {
                    let box = shape.path.boundingBoxOfPath
                    guard !box.isNull else { continue }    // a shadow with nothing to fall on
                    XCTAssertTrue(box.minX.isFinite && box.maxX.isFinite && box.minY.isFinite && box.maxY.isFinite, "\(act) at \(visitor.time)")
                }
                visitor.advance(1.0 / 20, cursor: CGPoint(x: 60, y: 200))
            }
        }
    }

    /// Layers are used again, and only told what is new.
    @MainActor func testTheStageForgetsWhatItShowedBefore() throws {
        func face(_ coat: Coat, _ costume: Costume?) -> Drawing {
            Drawing(shapes: FaceArtist.shapes(for: FacePose(), isContent: false, showsTongue: true, hangs: true, coat: coat, costume: costume,
                                              transform: .init(translationX: 130, y: 130)), lift: nil)
        }
        let paw = Drawing(shapes: PawArtist.shapes(for: Pose(y: 150), coat: .socks, style: .jelly, transform: .init(translationX: 130, y: 0)), lift: nil)
        func picture(after drawings: [[Drawing]]) throws -> Data {
            let view = StageView()
            view.frame = CGRect(x: 0, y: 0, width: 260, height: 260)
            for drawing in drawings { view.show(drawing, scale: 1) }
            let image = PawRenderer.image(size: view.frame.size, pixelScale: 1) { view.layer?.render(in: $0) }
            return try XCTUnwrap(image.dataProvider?.data as Data?)
        }
        for last in [[face(.calico, nil)], [paw]] {
            let fresh = try picture(after: [last])
            XCTAssertTrue(fresh.contains { $0 != 0 }, "drew nothing")
            XCTAssertEqual(try picture(after: [[face(.tuxedo, .santa), paw], [paw], [], last]), fresh)
        }
    }

    func testStylesRotateWithoutRepeating() {
        var rng = SeededGenerator(seed: 5)
        var last: PawStyle?
        var counts: [PawStyle: Int] = [:]
        for _ in 0..<400 {
            let style = PawStyle.next(after: last, using: &rng)
            XCTAssertNotEqual(style, last)
            counts[style, default: 0] += 1
            last = style
        }
        for style in PawStyle.allCases { XCTAssertGreaterThan(counts[style, default: 0], 70, "\(style)") }
    }

    /// Clear pixels that can't be reached from the image border.
    private func enclosedTransparentPixels(_ image: CGImage) throws -> Int {
        let data = try XCTUnwrap(image.dataProvider?.data as Data?)
        let width = image.width, height = image.height
        var clear = (0..<width * height).map { data[$0 / width * image.bytesPerRow + $0 % width * 4 + 3] < 128 }
        var queue = (0..<width * height).filter { i in
            clear[i] && (i % width == 0 || i % width == width - 1 || i < width || i >= width * (height - 1))
        }
        for i in queue { clear[i] = false }
        while let i = queue.popLast() {
            for j in [i - 1, i + 1, i - width, i + width] where j >= 0 && j < clear.count && clear[j] {
                clear[j] = false
                queue.append(j)
            }
        }
        return clear.filter { $0 }.count
    }
}
