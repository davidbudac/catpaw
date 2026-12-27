import CoreGraphics
import simd

/// What the cats made of pictures play with and bring. They share everything.
enum PictureThings: ThingArtist {
    private static let pieces = Pictures.pieces(of: "things")
    private static let wool = Wool(Pictures.image("things/wool"), dyes: YarnArtist.tints)
    static let threadLift: CGFloat? = 0

    static func prepare() { _ = (pieces, wool) }
    static subscript(name: String) -> Sprite? { pieces[name] }

    private static func show(_ name: String, _ transform: CGAffineTransform) -> [PawShape] {
        var canvas = Canvas(transform: transform)
        canvas.add(pieces[name])
        return canvas.shapes
    }

    static func gift(_ gift: Gift, _ transform: CGAffineTransform) -> [PawShape] { show("gift-\(gift.rawValue)", transform) }
    static func fish(_ transform: CGAffineTransform) -> [PawShape] { show("fish", transform) }
    static func heart(_ transform: CGAffineTransform) -> [PawShape] { show("heart", transform) }

    static func laser(at point: CGPoint, brightness: Double, _ transform: CGAffineTransform) -> [Drawing] {
        [Drawing(shapes: show("laser", CGAffineTransform(translationX: point.x, y: point.y).concatenating(transform)), lift: nil, opacity: brightness)]
    }

    static func ball(at center: CGPoint, radius: Double, turn: simd_quatd, color: Int, _ transform: CGAffineTransform) -> [PawShape] {
        // From the upper left of the screen, whichever edge the cat is behind.
        let across = sunlight(transform), light = simd_normalize(SIMD3(Float(across.dx), Float(across.dy), 0.62))
        let reach = CGFloat(Wool.reach), width = 2 * radius * hypot(transform.a, transform.b) * 2
        var canvas = Canvas(transform: transform)
        canvas.add(wool?.ball(turn: turn, light: light, dye: color, width: width).map {
            Sprite(frame: CGRect(x: -reach, y: -reach, width: reach * 2, height: reach * 2), images: [$0])
        }, CGAffineTransform(translationX: center.x, y: center.y).scaledBy(x: radius, y: radius))
        return canvas.shapes
    }

    /// Two plies around each other, darker underneath.
    static func thread(_ points: [SIMD2<Double>], color: Int, _ transform: CGAffineTransform) -> [PawShape] {
        let tint = YarnArtist.tints[color], line = YarnArtist.line(through: points), sun = sunlight(transform)
        var canvas = Canvas(transform: transform)
        canvas.add(line.stroked(3.4), tint.darkened(by: 0.42))
        canvas.add(line.stroked(2.5), tint.darkened(by: 0.08), CGAffineTransform(translationX: sun.dx * 0.5, y: sun.dy * 0.5))
        canvas.add(line.stroked(0.9), tint.lightened(by: 0.35), CGAffineTransform(translationX: sun.dx * 1.1, y: sun.dy * 1.1))
        // The twist stays with the thread: new yarn comes off the ball, not out of the hole.
        let twist = CGMutablePath()
        var next = 0.0, walked = 0.0
        for (a, b) in zip(points, points.dropFirst()) {
            let length = simd_distance(a, b)
            guard length > 1e-6 else { continue }
            let along = (b - a) / length, across = SIMD2(-along.y, along.x)
            while next < walked + length {
                let middle = a + along * (next - walked), way = along * 1.3 + across * 1.3
                twist.move(to: CGPoint(x: middle.x - way.x, y: middle.y - way.y))
                twist.addLine(to: CGPoint(x: middle.x + way.x, y: middle.y + way.y))
                next += 3.1
            }
            walked += length
        }
        if !twist.isEmpty { canvas.add(twist.stroked(0.6), tint.darkened(by: 0.38)) }
        return canvas.shapes
    }

    /// Where the light on the screen comes from, before the transform.
    private static func sunlight(_ transform: CGAffineTransform) -> CGVector {
        let turned = CGAffineTransform(a: transform.a, b: transform.b, c: transform.c, d: transform.d, tx: 0, ty: 0).inverted()
        let p = CGPoint(x: -0.5, y: -0.62).applying(turned), k = 0.8 / max(hypot(p.x, p.y), 1e-6)
        return CGVector(dx: p.x * k, dy: p.y * k)
    }
}
