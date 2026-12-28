import Metal
import QuartzCore
import simd
import XCTest
@testable import CatPaw

final class PictureTests: XCTestCase {
    private static let cats = [("real", PictureCat.real), ("film", PictureCat.film)]

    func testNothingIsMissing() {
        let needed = ["neck", "face", "ear-left", "ear-right", "yawn", "blep", "shut-left", "shut-right", "content-left", "content-right",
                      "eyeball", "iris", "pupil", "shade", "glint", "tongue", "arm", "sleeve", "claw", "paw", "paw-back", "tail"]
            + Costume.allCases.map { "hat-\($0.rawValue)" }
        for (name, cat) in Self.cats {
            for piece in needed { XCTAssertNotNil(cat[piece], "\(name) has no \(piece)") }
            XCTAssertEqual(cat.eyes.count, 2)
            XCTAssertEqual(cat.toes.count, 4)
        }
    }

    func testNoThingIsMissing() {
        for piece in ["fish", "heart", "laser"] + Gift.allCases.map({ "gift-\($0.rawValue)" }) { XCTAssertNotNil(PictureThings[piece], piece) }
        for color in YarnArtist.tints.indices {
            XCTAssertEqual(PictureThings.ball(at: .zero, radius: Yarn.radius, turn: simd_quatd(angle: 1, axis: SIMD3(1, 0, 0)), color: color, .identity).count, 1)
        }
    }

    /// The wool turns, the light doesn't, from whichever edge the ball came.
    func testLightComesFromAbove() {
        for edge in Edge.allCases {
            let turn = simd_quatd(angle: 2, axis: simd_normalize(SIMD3(1, 2, 0.5)))
            let transform = CGAffineTransform(translationX: 40, y: 40).rotated(by: edge.angle)
            let image = PawRenderer.image(size: CGSize(width: 80, height: 80), pixelScale: 1) { context in
                PawRenderer.draw(Drawing(shapes: PictureThings.ball(at: .zero, radius: 26, turn: turn, color: 0, transform), lift: nil), in: context)
            }
            let bytes = Self.pixels(of: image)
            func light(_ x: Int, _ y: Int) -> Int {
                (0..<100).reduce(0) { $0 + Int(bytes[((y + $1 / 10) * 80 + x + $1 % 10) * 4 + 2]) } / 100
            }
            XCTAssertGreaterThan(light(26, 24), light(46, 48) + 25, "\(edge)")
        }
    }

    /// Yarn is lit afresh for every frame in which it rolls.
    func testWoolIsQuick() {
        // As large as it gets.
        let place = CGAffineTransform(scaleX: Preferences.sizes.upperBound, y: Preferences.sizes.upperBound)
        var turn = simd_quatd(angle: 0, axis: SIMD3(1, 0, 0))
        _ = PictureThings.ball(at: .zero, radius: 26, turn: turn, color: 1, place)
        let start = Date()
        for i in 1...10 {
            turn = simd_quatd(angle: Double(i) * 0.1, axis: SIMD3(1, 0, 0))
            _ = PictureThings.ball(at: .zero, radius: 26, turn: turn, color: 1, place)
        }
        let ms = Date().timeIntervalSince(start) * 100
        print("wool: \(String(format: "%.2f", ms)) ms")
        #if !DEBUG
        XCTAssertLessThan(ms, 4)
        #endif
    }

    func testHiddenHeadIsOffStage() throws {
        let size = CGSize(width: 320, height: 200)
        for kind in Design.Kind.offered {
            for edge in [Edge.top, .bottom, .left, .right] {
                for costume in [nil] + Costume.allCases {
                    var rng = SeededGenerator(seed: 1)
                    let player = FacePlayer(.curious, edge: edge, temperament: .feline, using: &rng)
                    let look = Look(coat: .ginger, style: .jelly, costume: costume, design: Design(kind: kind))
                    // Pieces have empty borders, so go by what can be seen.
                    let visible = Self.pixels(of: PawRenderer.image(size: size) { context in
                        for shape in player.drawings(look, in: .init(translationX: size.width / 2, y: 0)).flatMap(\.shapes) {
                            PawRenderer.draw(Drawing(shapes: [shape], lift: nil), in: context)
                        }
                    })
                    XCTAssertEqual(visible.max(), 0, "\(kind) from \(edge) in \(String(describing: costume))")
                }
            }
        }
    }

    /// These have more chin than the drawn cat, and like it scratched.
    func testChinCanBeTouched() {
        for design in [nil] + Design.Kind.offered.map({ Design(kind: $0) }) {
            var rng = SeededGenerator(seed: 1)
            var player = Act.wash.visitor(from: .bottom, in: CGRect(x: -300, y: 0, width: 600, height: 300), toward: .zero, temperament: .feline, using: &rng)
            player.wear(Look(coat: .ginger, style: .jelly, design: design))
            guard let wash = player as? WashPlayer else { return XCTFail() }
            var (face, time) = (wash.face, 0.0)
            while time < 0.6 { face.advance(1 / 60, cursor: CGPoint(x: 900, y: 900)); time += 1 / 60 }
            XCTAssertTrue(face.catchesClick(at: CGPoint(x: 0, y: 50).applying(face.headTransform)))
            XCTAssertEqual(face.catchesClick(at: CGPoint(x: 0, y: 72).applying(face.headTransform)), design != nil)
        }
    }

    func testPortraits() {
        for kind in Design.Kind.offered { XCTAssertNotNil(kind.artist.portrait) }
    }

    /// The layers on screen show the same as the pictures in the README.
    func testStageMatchesRenderer() throws {
        let size = CGSize(width: 260, height: 300)
        for kind in Design.Kind.offered {
            let design = Design(kind: kind)
            let head = HeadPose(face: FacePose(gaze: CGPoint(x: 0.6, y: 0.2), open: 0.6, pupil: 0.8, ears: -0.3), hangs: true)
            let scenes = [
                Drawing(shapes: design.face(for: head, costume: .santa, transform: .init(translationX: 130, y: 150).rotated(by: 0.1)), lift: nil),
                Drawing(shapes: design.paw(for: Pose(x: 20, y: 190, wrist: 0.3, bow: 0.4, splay: 0.6, claws: 1), shoulder: 0, costume: .santa,
                                           transform: .init(translationX: 130, y: 0)), lift: nil),
            ]
            var rng = SeededGenerator(seed: 3)
            var yarn = Act.yarn.visitor(from: .top, in: CGRect(x: -130, y: 0, width: 260, height: 300), toward: CGPoint(x: 30, y: 190), temperament: .feline, using: &rng)
            while yarn.time < 0.75 { yarn.advance(1 / 60, cursor: CGPoint(x: 30, y: 190)) }
            let look = Look(coat: .ginger, style: .jelly, design: design), middle = CGAffineTransform(translationX: 130, y: 0)
            let played = yarn.drawings(look, in: middle).map { Drawing(shapes: $0.shapes, lift: nil) }
                + [Drawing(shapes: PictureThings.gift(.key, .init(translationX: 60, y: 220).rotated(by: 0.3)), lift: nil)]
            for (i, scene) in (scenes + played).enumerated() {
                let live = try XCTUnwrap(Self.pixels(of: scene, size: size)), offline = Self.pixels(of: PawRenderer.image(size: size) { context in
                    context.setFillColor(.white)
                    context.fill(CGRect(origin: .zero, size: size))
                    PawRenderer.draw(scene, in: context)
                })
                let difference = zip(live, offline).reduce(0.0) { $0 + abs(Double($1.0) - Double($1.1)) } / Double(live.count)
                print("\(kind) \(i): \(difference)")
                XCTAssertLessThan(difference, 1.5, "\(kind) \(i)")
            }
        }
    }

    private static func pixels(of image: CGImage) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return bytes
    }

    /// What Core Animation makes of it, on white, at two pixels to a point.
    private static func pixels(of drawing: Drawing, size: CGSize) throws -> [UInt8]? {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { throw XCTSkip("No graphics here") }
        let width = Int(size.width) * 2, height = Int(size.height) * 2
        let texture = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        texture.usage = [.renderTarget, .shaderRead]
        texture.storageMode = .shared
        guard let target = device.makeTexture(descriptor: texture) else { return nil }

        // In its own window, for AppKit to turn it the way it does on screen.
        let window = StageWindow()
        window.setContentSize(size)
        window.stage.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        window.stage.show([drawing], scale: 1)
        let root = CALayer(), stage = CALayer()
        root.frame = CGRect(x: 0, y: 0, width: width, height: height)
        root.backgroundColor = .white
        stage.isGeometryFlipped = try XCTUnwrap(window.stage.layer).contentsAreFlipped()
        XCTAssertTrue(stage.isGeometryFlipped)
        stage.anchorPoint = .zero
        stage.bounds = CGRect(origin: .zero, size: size)
        stage.setAffineTransform(CGAffineTransform(scaleX: 2, y: 2))
        root.addSublayer(stage)
        window.stage.layer?.sublayers?.forEach(stage.addSublayer)

        let renderer = CARenderer(mtlTexture: target, options: [kCARendererColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                                   kCARendererMetalCommandQueue: queue])
        renderer.layer = root
        renderer.bounds = root.bounds
        CATransaction.flush()
        renderer.beginFrame(atTime: 0, timeStamp: nil)
        renderer.addUpdate(renderer.bounds)
        renderer.render()
        renderer.endFrame()
        // Whatever comes next in the queue is done after it.
        let wait = queue.makeCommandBuffer()!
        wait.commit()
        wait.waitUntilCompleted()
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        // The first row is the bottom one.
        for row in 0..<height {
            bytes.withUnsafeMutableBytes {
                target.getBytes($0.baseAddress! + (height - 1 - row) * width * 4, bytesPerRow: width * 4,
                                from: MTLRegionMake2D(0, row, width, 1), mipmapLevel: 0)
            }
        }
        if let folder = ProcessInfo.processInfo.environment["CATPAW_DUMP"] {
            let context = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            try PreviewRenderer.write(context.makeImage()!, to: URL(filePath: folder).appending(path: "\(UUID().uuidString).png"))
        }
        return bytes
    }
}
