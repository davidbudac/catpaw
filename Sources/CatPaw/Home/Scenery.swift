import simd
import SwiftUI

/// What the weather is like where the cat lives: the same as on the website,
/// at about the same time as where you are.
enum Sky: CaseIterable {
    case morning, noon, tea, dusk, night

    init(hour: Int) {
        self = switch hour {
        case 5..<10: .morning
        case 10..<14: .noon
        case 14..<17: .tea
        case 17..<21: .dusk
        default: .night
        }
    }

    static var now: Sky { Sky(hour: Calendar.current.component(.hour, from: Date())) }

    private struct Colors {
        var top: UInt32, bottom: UInt32, far: UInt32, near: UInt32
        /// The sun or the moon, as fractions of the picture.
        var lamp: (x: CGFloat, y: CGFloat, color: UInt32)
        var clouds: UInt32?
    }

    private var colors: Colors {
        switch self {
        case .morning: Colors(top: 0xA9D6F5, bottom: 0xDFF1FB, far: 0xA5D6B4, near: 0x7CC096, lamp: (0.78, 0.4, 0xFFF3C4), clouds: 0xFFFFFF)
        case .noon: Colors(top: 0x8FD0EE, bottom: 0xFDF0C8, far: 0xC9DC8C, near: 0x9EC76B, lamp: (0.24, 0.3, 0xFFF6CF), clouds: 0xFFFFFF)
        case .tea: Colors(top: 0xFFD9A8, bottom: 0xFFF0D2, far: 0xEFB489, near: 0xDC9270, lamp: (0.7, 0.45, 0xFFFBE6), clouds: 0xFFF6E6)
        case .dusk: Colors(top: 0xF29A9A, bottom: 0xFFD3A6, far: 0xB9759B, near: 0x8F5688, lamp: (0.3, 0.62, 0xFFF0C9), clouds: 0xFFD9C9)
        case .night: Colors(top: 0x2B2552, bottom: 0x56407C, far: 0x3A2F66, near: 0x2A224D, lamp: (0.76, 0.27, 0xFBEEB8))
        }
    }

    /// A deeper shade of something, a little towards plum.
    private static func line(_ hex: UInt32, _ amount: CGFloat) -> CGColor { Tint(hex).mixed(with: Tint(0x4A2236), amount).cgColor }

    func draw(in c: CGContext, size: CGSize) {
        let colors = colors, w = size.width, h = size.height
        c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [Tint(colors.top).cgColor, Tint(colors.bottom).cgColor] as CFArray, locations: nil)!,
                             start: .zero, end: CGPoint(x: 0, y: h), options: [])
        if self == .night {
            for i in 0..<46 {
                func scatter(_ step: Double) -> CGFloat { (Double(i) * step).truncatingRemainder(dividingBy: 1) }
                c.setFillColor(Tint(0xF6E9C9).faded(to: 0.35 + (Double(i) * 0.37).truncatingRemainder(dividingBy: 0.6)).cgColor)
                c.fillEllipse(in: CGRect(x: scatter(0.6180339) * w, y: scatter(0.7548776) * h * 0.72, width: 0, height: 0)
                    .insetBy(dx: i % 7 == 0 ? -2 : -1.1, dy: i % 7 == 0 ? -2 : -1.1))
            }
        }
        let lamp = CGPoint(x: colors.lamp.x * w, y: colors.lamp.y * h), r = min(w, h) * 0.085
        c.setFillColor(Tint(colors.lamp.color).cgColor)
        c.addArc(center: lamp, radius: r, startAngle: 0.38, endAngle: self == .night ? 4.72 : 0.38 + 2 * .pi, clockwise: false)
        if self == .night {
            c.addQuadCurve(to: CGPoint(x: lamp.x + r * cos(0.38), y: lamp.y + r * sin(0.38)), control: CGPoint(x: lamp.x - r * 0.42, y: lamp.y + r * 0.42))
        }
        c.fillPath()
        if let clouds = colors.clouds {
            let s = min(w, h * 1.7) / 620, edge = Self.line(colors.top, 0.18)
            Self.cloud(at: CGPoint(x: w * 0.1, y: h * 0.36), s * 1.1, Tint(clouds).cgColor, edge, in: c)
            Self.cloud(at: CGPoint(x: w * 0.62, y: h * 0.24), s * 0.8, Tint(clouds).cgColor, edge, in: c)
        }
        Self.hill([0.72, 0.56, 0.72, 0.78, 0.83, 0.62, 0.66], colors.far, size, in: c)
        Self.hill([0.93, 0.84, 0.78, 0.84, 0.9, 0.94, 0.82], colors.near, size, in: c)
    }

    private static func cloud(at p: CGPoint, _ s: CGFloat, _ fill: CGColor, _ edge: CGColor, in c: CGContext) {
        let path = CGMutablePath()
        for (x, y, r) in [(0, 0, 20), (24, -13, 25), (54, -5, 21), (76, 5, 14)] as [(CGFloat, CGFloat, CGFloat)] {
            path.addEllipse(in: CGRect(x: p.x + (x - r) * s, y: p.y + (y - r) * s, width: 2 * r * s, height: 2 * r * s))
        }
        path.addRoundedRect(in: CGRect(x: p.x - 20 * s, y: p.y - 2 * s, width: 110 * s, height: 21 * s), cornerWidth: 10 * s, cornerHeight: 10 * s)
        c.setStrokeColor(edge)
        c.setLineWidth(2.5)
        c.addPath(path)
        c.strokePath()
        c.setFillColor(fill)
        c.addPath(path)
        c.fillPath()
    }

    private static func hill(_ y: [CGFloat], _ fill: UInt32, _ size: CGSize, in c: CGContext) {
        let w = size.width, h = size.height, path = CGMutablePath()
        path.move(to: CGPoint(x: -10, y: h + 10))
        path.addLine(to: CGPoint(x: -10, y: y[0] * h))
        path.addCurve(to: CGPoint(x: w * 0.58, y: y[3] * h), control1: CGPoint(x: w * 0.22, y: y[1] * h), control2: CGPoint(x: w * 0.4, y: y[2] * h))
        path.addCurve(to: CGPoint(x: w + 10, y: y[6] * h), control1: CGPoint(x: w * 0.74, y: y[4] * h), control2: CGPoint(x: w * 0.88, y: y[5] * h))
        path.addLine(to: CGPoint(x: w + 10, y: h + 10))
        c.addPath(path)
        c.setFillColor(Tint(fill).cgColor)
        c.fillPath()
        c.addPath(path)
        c.setStrokeColor(line(fill, 0.3))
        c.setLineWidth(1.75)
        c.strokePath()
    }
}

struct Scenery: View {
    let sky: Sky

    var body: some View {
        ZStack {
            Canvas { context, size in context.withCGContext { sky.draw(in: $0, size: size) } }
                .id(sky)    // so that one fades into the other
                .transition(.opacity)
        }
        .accessibilityHidden(true)
    }
}

/// Somebody is asleep under these.
struct Snores: View {
    @Environment(\.accessibilityReduceMotion) private var isCalm
    @State private var isUp = false

    var body: some View {
        ZStack {
            ForEach(Array([("z", 17.0, 0.0, 0.0), ("z", 22, -19, -17), ("Z", 28, -43, -36)].enumerated()), id: \.offset) { i, z in
                Text(z.0).font(Font(Lettering.title(z.1, for: "z"))).foregroundStyle(Color(0xFBEEB8))
                    .offset(x: z.2, y: z.3 + (isUp ? -3 : 2))
                    .animation(isCalm ? nil : .easeInOut(duration: 2.1).repeatForever().delay(Double(i) * 0.35), value: isUp)
            }
        }
        .onAppear { isUp = true }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: Small pictures

/// Things from the cat's world, each drawn once and kept.
enum Picture {
    private static var drawn: [String: CGImage] = [:]

    private static func picture(_ key: String, _ width: CGFloat, _ height: CGFloat, _ draw: (CGContext) -> Void) -> Image {
        let image = drawn[key] ?? PawRenderer.image(size: CGSize(width: width, height: height), draw)
        drawn[key] = image
        return Image(decorative: image, scale: 2)
    }

    /// Reaching or looking up from the bottom of a picture.
    private static func below(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat) -> CGAffineTransform {
        CGAffineTransform(translationX: x, y: y).rotated(by: Edge.bottom.angle).scaledBy(x: size, y: size)
    }

    private static let sitter: FacePlayer = {
        var rng = SeededGenerator(seed: 4)
        var player = FacePlayer(.curious, edge: .bottom, side: 1, temperament: .feline, using: &rng)
        player.stay()
        while player.time < 1.6 { player.advance(1.0 / 60, cursor: CGPoint(x: 0, y: -200)) }
        return player
    }()

    static func face(_ coat: Coat) -> Image {
        picture("face \(coat)", 80, 80) { context in
            for drawing in sitter.drawings(Look(coat: coat, style: .jelly), in: below(40, 71, 0.5)) {
                PawRenderer.draw(drawing.shapes, in: context, shadow: false)
            }
        }
    }

    /// All of them at once, if it can't decide.
    static func paw(_ style: PawStyle?, _ coat: Coat) -> Image {
        picture("paw \(style?.rawValue ?? "any") \(coat)", 80, 88) { context in
            func one(_ style: PawStyle, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat) {
                PawRenderer.draw(PawArtist.shapes(for: Pose(y: 92, wrist: 0.06, splay: 0.45), coat: coat, style: style, transform: below(x, y, size)),
                                 in: context, shadow: false)
            }
            guard let style else {
                one(.fluffy, 20, 74, 0.46)
                one(.mochi, 60, 74, 0.46)
                return one(.jelly, 40, 100, 0.5)
            }
            one(style, 40, 104, 0.72)
        }
    }

    /// Only the outline of what you have yet to find.
    static func gift(_ gift: Gift, isFound: Bool = true) -> Image {
        picture("gift \(gift) \(isFound)", 88, 88) { context in
            var shapes = GiftArtist.shapes(gift, transform: CGAffineTransform(translationX: 44, y: 44).scaledBy(x: 1.35, y: 1.35))
            if !isFound { shapes = shapes.map { PawShape(path: $0.path, tint: Paint.silhouette) } }
            PawRenderer.draw(shapes, in: context, shadow: false)
        }
    }

    static func toy(_ act: Act) -> Image {
        picture("toy \(act)", 64, 46) { context in
            let middle = CGAffineTransform(translationX: 32, y: 24)
            switch act {
            case .treat:
                PawRenderer.draw(ToyArtist.fish(CGAffineTransform(translationX: 29, y: 24).rotated(by: -0.12)), in: context, shadow: false)
            case .yarn:
                let thread = [SIMD2(36.0, 38), SIMD2(44, 41), SIMD2(51, 38), SIMD2(57, 37), SIMD2(63, 40)]
                PawRenderer.draw(YarnArtist.thread(thread, tint: YarnArtist.tints[2], transform: .identity), in: context, shadow: false)
                PawRenderer.draw(YarnArtist.ball(at: CGPoint(x: 29, y: 23), radius: 17, turn: simd_quatd(angle: 0.7, axis: simd_normalize(SIMD3(1, 1, 0))),
                                                 tint: YarnArtist.tints[2], transform: .identity), in: context, shadow: false)
            default:
                ToyArtist.laser(at: .zero, brightness: 1, middle.scaledBy(x: 0.9, y: 0.9)).forEach { PawRenderer.draw($0, in: context) }
            }
        }
    }

    /// Holding on to the edge of something from behind.
    static func grip(_ coat: Coat) -> Image {
        picture("grip \(coat)", 50, 50) { context in
            PawRenderer.draw(PawArtist.shapes(for: Pose(y: 16, splay: 0.3), coat: coat, style: .chubby, palmDown: true,
                                              transform: CGAffineTransform(translationX: 25, y: 0).scaledBy(x: 0.46, y: 0.46)), in: context, shadow: false)
        }
    }
}
