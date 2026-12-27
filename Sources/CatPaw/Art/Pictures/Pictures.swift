import CoreGraphics
import Foundation
import ImageIO

/// A picture cut to size, or several of the same thing on its way from one state to another.
struct Sprite {
    /// What it fills, in the frame of whatever it belongs to: a head, a paw, a tail. y down.
    let frame: CGRect
    let images: [CGImage]
}

/// Reads what `scripts/pictures.py` has made.
enum Pictures {
    private struct Rig: Decodable {
        struct Piece: Decodable {
            let x, y, width, height: CGFloat
            let frames: Int
        }
        let pieces: [String: Piece]
    }

    /// In the app they are ordinary resources; `swift run` and the tests have them in a bundle beside the binary.
    private static let folder: URL = {
        if let packed = Bundle.main.resourceURL?.appending(path: "Pictures"), FileManager.default.fileExists(atPath: packed.path) { return packed }
        return (Bundle.module.resourceURL ?? Bundle.module.bundleURL).appending(path: "Pictures")
    }()

    static func rig<T: Decodable>(_ type: T.Type, of name: String) -> T {
        guard let data = try? Data(contentsOf: folder.appending(path: "\(name)/rig.json")), let rig = try? JSONDecoder().decode(type, from: data)
        else { fatalError("The pictures of \(name) are missing from \(folder.path)") }
        return rig
    }

    static func pieces(of name: String) -> [String: Sprite] {
        var sprites: [String: Sprite] = [:]
        for (key, piece) in rig(Rig.self, of: name).pieces {
            guard let sheet = image("\(name)/\(key)") else { fatalError("\(name)/\(key).webp is missing") }
            let width = sheet.width / piece.frames
            sprites[key] = Sprite(frame: CGRect(x: piece.x, y: piece.y, width: piece.width, height: piece.height),
                                  images: (0..<piece.frames).compactMap {
                                      sheet.cropping(to: CGRect(x: $0 * width, y: 0, width: width, height: sheet.height))
                                  })
        }
        return sprites
    }

    /// Decoded right away, rather than in the middle of the first move.
    static func image(_ name: String) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(folder.appending(path: "\(name).webp") as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        return redraw(width: image.width, height: image.height) { $0.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height)) }
    }

    /// Four bytes to a pixel: blue, green, red and opacity.
    static func redraw(width: Int, height: Int, _ draw: (CGContext) -> Void) -> CGImage? {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        context.map(draw)
        return context?.makeImage()
    }
}
