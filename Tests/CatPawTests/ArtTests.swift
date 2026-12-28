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
