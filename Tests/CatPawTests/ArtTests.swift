import XCTest
@testable import CatPaw

final class ArtTests: XCTestCase {
    /// The old art had see-through crescents around every toe bean.
    func testPawHasNoHoles() throws {
        let size = CGSize(width: 260, height: 300)
        for coat in Coat.allCases {
            for (wrist, splay) in [(0.0, -1.0), (0.4, 0.0), (-0.4, 1.0)] {
                let pose = Pose(x: 20, y: 180, wrist: wrist, bow: 0.5, splay: splay)
                let image = PawRenderer.image(size: size, pixelScale: 1) { context in
                    PawRenderer.draw(PawArtist.shapes(for: pose, coat: coat, transform: .init(translationX: 130, y: 0)),
                                     in: context, shadow: false)
                }
                XCTAssertEqual(try enclosedTransparentPixels(image), 0, "\(coat) wrist \(wrist) splay \(splay)")
            }
        }
    }

    func testHiddenPawIsOffStage() {
        for shape in PawArtist.shapes(for: Pose(y: Pose.hiddenDepth, splay: 1, lift: 1.2), coat: .tuxedo, transform: .identity) {
            XCTAssertLessThanOrEqual(shape.path.boundingBoxOfPath.maxY, 0)
        }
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
