import CoreGraphics
import simd

/// Draws what the cat plays with, and what it brings.
protocol ThingArtist {
    /// About 44 units across, centred on the origin, y down.
    static func gift(_ gift: Gift, _ transform: CGAffineTransform) -> [PawShape]
    static func fish(_ transform: CGAffineTransform) -> [PawShape]
    static func heart(_ transform: CGAffineTransform) -> [PawShape]
    /// `color` is one of the four that yarn comes in.
    static func ball(at center: CGPoint, radius: Double, turn: simd_quatd, color: Int, _ transform: CGAffineTransform) -> [PawShape]
    static func thread(_ points: [SIMD2<Double>], color: Int, _ transform: CGAffineTransform) -> [PawShape]
    static func laser(at point: CGPoint, brightness: Double, _ transform: CGAffineTransform) -> [Drawing]
    /// How high the thread lies, for its shadow.
    static var threadLift: CGFloat? { get }
}

/// Flat, like the drawn cat.
enum DrawnThings: ThingArtist {
    static let threadLift: CGFloat? = nil

    static func gift(_ gift: Gift, _ transform: CGAffineTransform) -> [PawShape] { GiftArtist.shapes(gift, transform: transform) }
    static func fish(_ transform: CGAffineTransform) -> [PawShape] { ToyArtist.fish(transform) }
    static func heart(_ transform: CGAffineTransform) -> [PawShape] { [FaceArtist.heart(transform)].compactMap { $0 } }

    static func ball(at center: CGPoint, radius: Double, turn: simd_quatd, color: Int, _ transform: CGAffineTransform) -> [PawShape] {
        YarnArtist.ball(at: center, radius: radius, turn: turn, tint: YarnArtist.tints[color], transform: transform)
    }

    static func thread(_ points: [SIMD2<Double>], color: Int, _ transform: CGAffineTransform) -> [PawShape] {
        YarnArtist.thread(points, tint: YarnArtist.tints[color], transform: transform)
    }

    static func laser(at point: CGPoint, brightness: Double, _ transform: CGAffineTransform) -> [Drawing] {
        ToyArtist.laser(at: point, brightness: brightness, transform)
    }
}

extension Look {
    var things: any ThingArtist.Type { design?.kind.artist.things ?? DrawnThings.self }
}
