import CoreGraphics
import Foundation

/// A piece of something long that bends: an arm, a sleeve or a tail.
struct Strip {
    let sprite: Sprite
    /// Where it ends, in the frame of the whole.
    let end: CGFloat

    static let pitch: CGFloat = 12
    /// Fades in over the piece before it, which in turn goes on underneath, so that a bend doesn't open a gap.
    static let overlap: CGFloat = 6
}

/// The pictures one cat is made of, and where they go. Made by `scripts/pictures.py`.
final class PictureCat {
    static let real = PictureCat("real")
    static let film = PictureCat("film")

    struct Eye: Decodable {
        let x, y: CGFloat
        /// Radius of the iris.
        let iris: CGFloat
        /// Of the pupil when the cat is relaxed, relative to the iris.
        let pupil: CGFloat
        /// The opening between the lids, relative to the centre of the eye.
        let opening: [CGPoint]
        /// The height at which the lids meet.
        let seam: CGFloat
    }

    struct Toe: Decodable {
        /// Its tip, and the way it points: 0 is straight down.
        let x, y, angle: CGFloat
    }

    private struct Rig: Decodable {
        let eyes: [Eye]
        let toes: [Toe]
        /// Where the tongue comes out.
        let mouth: CGPoint
        /// How far the head reaches below its centre.
        let chin: CGFloat
        let rim: String
        let print: String
    }

    let eyes: [Eye]
    let toes: [Toe]
    let mouth: CGPoint
    let chin: CGFloat
    /// The dark edge of the eyelids, and the mark a paw leaves.
    let rim, print: Tint
    let arm, sleeve, tail: [Strip]
    private let sprites: [String: Sprite]

    subscript(name: String) -> Sprite? { sprites[name] }

    private init(_ name: String) {
        let rig = Pictures.rig(Rig.self, of: name), sprites = Pictures.pieces(of: name)
        self.sprites = sprites
        (eyes, toes, mouth, chin) = (rig.eyes, rig.toes, rig.mouth, rig.chin)
        (rim, print) = (Tint(UInt32(rig.rim, radix: 16) ?? 0), Tint(UInt32(rig.print, radix: 16) ?? 0))
        (arm, sleeve, tail) = (Self.strips(sprites["arm"]), Self.strips(sprites["sleeve"]), Self.strips(sprites["tail"]))
    }

    /// The head on its own, without loading everything else.
    static func portrait(_ name: String) -> Sprite? {
        Pictures.image("\(name)/portrait").map {
            Sprite(frame: CGRect(x: -88, y: -108, width: 176, height: 200), images: [$0])
        }
    }

    /// From the far end to the near one, which goes on top.
    private static func strips(_ whole: Sprite?) -> [Strip] {
        guard let whole, let image = whole.images.first else { return [] }
        let scale = CGFloat(image.height) / whole.frame.height
        let count = Int(whole.frame.height / Strip.pitch)
        return (0..<count).reversed().compactMap { i in
            let end = whole.frame.maxY - CGFloat(i) * Strip.pitch
            let top = max(end - Strip.pitch - Strip.overlap, whole.frame.minY), bottom = min(end + Strip.overlap, whole.frame.maxY)
            let rows = CGRect(x: 0, y: ((top - whole.frame.minY) * scale).rounded(), width: CGFloat(image.width),
                              height: ((bottom - top) * scale).rounded())
            guard let piece = image.cropping(to: rows) else { return nil }
            let faded = Pictures.redraw(width: piece.width, height: piece.height) { context in
                context.draw(piece, in: CGRect(x: 0, y: 0, width: piece.width, height: piece.height))
                guard i < count - 1 else { return }
                let fade = CGGradient(colorsSpace: nil, colors: [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 1)] as CFArray, locations: nil)!
                context.setBlendMode(.destinationIn)
                context.drawLinearGradient(fade, start: CGPoint(x: 0, y: CGFloat(piece.height)),
                                           end: CGPoint(x: 0, y: CGFloat(piece.height) - Strip.overlap * scale),
                                           options: .drawsAfterEndLocation)
            }
            return faded.map {
                Strip(sprite: Sprite(frame: CGRect(x: whole.frame.minX, y: top - end, width: whole.frame.width, height: bottom - top), images: [$0]),
                      end: end)
            }
        }
    }
}
