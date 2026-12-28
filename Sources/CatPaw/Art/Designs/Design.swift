import CoreGraphics
import Dispatch

/// Entirely different ways to draw the cat. Unlike coats and paws, a design
/// brings its own shapes, face, markings and colours.
///
/// The ones made of pictures are in Settings. The others are being tried out:
/// `swift run CatPaw play hunt -design folk -colorway 1`.
struct Design: Equatable {
    enum Kind: String, CaseIterable, Identifiable {
        case real, film, doodle, dumpling, stardust, folk, plush

        var artist: any DesignArtist.Type {
            switch self {
            case .real: RealKitten.self
            case .film: FilmStar.self
            case .doodle: Doodle.self
            case .dumpling: Dumpling.self
            case .stardust: Stardust.self
            case .folk: Folk.self
            case .plush: Plush.self
            }
        }

        static let offered: [Kind] = [.real, .film]
        var id: String { rawValue }

        var title: String {
            switch self {
            case .real: "Real Kitten"
            case .film: "Film Star"
            default: rawValue.capitalized
            }
        }
    }

    var kind: Kind
    /// Every design that is being tried out comes in three.
    var colorway = 0

    static let colorways = 3

    /// How much further up than the drawn one this head has to go to be out of sight.
    var tuck: CGFloat { max(kind.artist.chin - 64, 0) }

    /// Gets everything ready in the background, well before it is needed.
    func prepare() {
        DispatchQueue.global(qos: .utility).async { [kind] in kind.artist.prepare() }
    }

    func paw(for pose: Pose, shoulder: Double, costume: Costume? = nil, palmDown: Bool = false, transform: CGAffineTransform) -> [PawShape] {
        var canvas = Canvas(transform: transform, costume: costume, palmDown: palmDown)
        let limb = Limb(pose: pose, shoulder: shoulder, metrics: kind.artist.metrics)
        kind.artist.init(colorway: colorway).drawPaw(pose, limb, on: &canvas)
        return canvas.shapes
    }

    func print(for pose: Pose, shoulder: Double, transform: CGAffineTransform) -> [PawShape] {
        var canvas = Canvas(transform: transform)
        canvas.local = Limb(pose: pose, shoulder: shoulder, metrics: kind.artist.metrics).pawTransform(pose)
        kind.artist.init(colorway: colorway).drawPrint(on: &canvas)
        return canvas.shapes
    }

    func face(for head: HeadPose, costume: Costume? = nil, transform: CGAffineTransform) -> [PawShape] {
        var canvas = Canvas(transform: transform, costume: costume)
        kind.artist.init(colorway: colorway).drawFace(head, on: &canvas)
        return canvas.shapes
    }

    /// Licking something beside the mouth. Empty if the ordinary tongue will do.
    func tongue(toward side: Double, reach: Double, transform: CGAffineTransform) -> [PawShape] {
        var canvas = Canvas(transform: transform)
        kind.artist.init(colorway: colorway).tongue(toward: side, reach: reach, on: &canvas)
        return canvas.shapes
    }

    func tail(along spine: [(point: CGPoint, heading: Double)], transform: CGAffineTransform) -> [PawShape] {
        var canvas = Canvas(transform: transform)
        kind.artist.init(colorway: colorway).drawTail(TailLine(spine: spine), on: &canvas)
        return canvas.shapes
    }
}

/// What the head is doing, for a design to draw upright around the origin, y down.
struct HeadPose {
    var face: FacePose
    var isContent = false
    var showsTongue = false
    var yawn: CGFloat = 0
    var hangs = false

    var open: CGFloat { min(max(face.open, 0), 1.3) }
    var isShut: Bool { open <= 0.14 }
    /// From -1 to 1 each way.
    var gaze: CGPoint { CGPoint(x: min(max(face.gaze.x, -1), 1), y: min(max(face.gaze.y, -1), 1)) }
    var gape: CGFloat? { yawn > 0.04 ? min(yawn, 1.1) : nil }

    /// Turns about the base of an ear, given for the right one.
    func ear(_ side: CGFloat, base: CGPoint) -> CGAffineTransform {
        CGAffineTransform(scaleX: side, y: 1).translatedBy(x: base.x, y: base.y).rotated(by: (1 - face.ears) * 0.3)
    }
}

protocol DesignArtist {
    /// Only the widths of the arm are used.
    static var metrics: PawStyle.Metrics { get }
    /// How far the head reaches below its centre, tilted or not.
    static var chin: CGFloat { get }
    /// How much further from the face a big paw stays while washing it.
    static var elbowRoom: CGFloat { get }
    /// A small picture of the head, if posing it takes a while.
    static var portrait: Sprite? { get }
    /// Its toys and gifts.
    static var things: any ThingArtist.Type { get }
    /// Loads what takes a while to load.
    static func prepare()
    init(colorway: Int)
    func drawPaw(_ pose: Pose, _ limb: Limb, on canvas: inout Canvas)
    /// In the paw's own frame: the palm's centre at the origin and toes toward +y.
    func drawPrint(on canvas: inout Canvas)
    func drawFace(_ head: HeadPose, on canvas: inout Canvas)
    func drawTail(_ tail: TailLine, on canvas: inout Canvas)
    func tongue(toward side: Double, reach: Double, on canvas: inout Canvas)
}

extension DesignArtist {
    static var chin: CGFloat { 64 }
    static var elbowRoom: CGFloat { 0 }
    static var portrait: Sprite? { nil }
    static var things: any ThingArtist.Type { DrawnThings.self }
    static func prepare() {}
    func tongue(toward side: Double, reach: Double, on canvas: inout Canvas) {}

    static func arm(wrist: CGFloat, shoulderGain: CGFloat, palmGain: CGFloat) -> PawStyle.Metrics {
        var metrics = PawStyle.Metrics()
        (metrics.wrist, metrics.shoulderGain, metrics.palmGain) = (wrist, shoulderGain, palmGain)
        return metrics
    }
}

/// Collects shapes, back to front.
struct Canvas {
    let transform: CGAffineTransform
    /// Applied before `transform`; set it to draw in the paw's own frame.
    var local = CGAffineTransform.identity
    let costume: Costume?
    /// The paw is seen from the back, without its beans.
    let palmDown: Bool
    private(set) var shapes: [PawShape] = []

    init(transform: CGAffineTransform, costume: Costume? = nil, palmDown: Bool = false) {
        (self.transform, self.costume, self.palmDown) = (transform, costume, palmDown)
    }

    mutating func add(_ path: CGPath, _ tint: Tint, _ place: CGAffineTransform = .identity) {
        var full = place.concatenating(local).concatenating(transform)
        if let path = path.copy(using: &full) { shapes.append(PawShape(path: path, tint: tint)) }
    }

    /// One frame of it, or two on top of each other: 0 is the first and 1 the last.
    mutating func add(_ sprite: Sprite?, at progress: CGFloat = 0, _ place: CGAffineTransform = .identity, opacity: CGFloat = 1,
                      within path: CGPath? = nil) {
        guard let sprite else { return }
        let outer = local.concatenating(transform), full = place.concatenating(outer)
        var (own, shared) = (full, outer)
        let area = path?.copy(using: &shared) ?? CGPath(rect: sprite.frame, transform: &own)
        func add(_ i: Int, _ opacity: CGFloat) {
            let picture = Picture(image: sprite.images[i], frame: sprite.frame, place: full, opacity: opacity, isClipped: path != nil)
            shapes.append(PawShape(path: area, tint: Tint(0), picture: picture))
        }
        let position = min(max(progress, 0), 1) * CGFloat(sprite.images.count - 1), i = Int(position), rest = position - CGFloat(i)
        add(i, opacity)
        if rest > 0.04 { add(i + 1, opacity * rest) }
    }
}

/// The tail's centreline: 0 is where it starts, 1 the tip.
struct TailLine {
    let spine: [(point: CGPoint, heading: Double)]
    var plumpness: CGFloat = 1
    var length: CGFloat { zip(spine, spine.dropFirst()).reduce(0) { $0 + hypot($1.1.point.x - $1.0.point.x, $1.1.point.y - $1.0.point.y) } }

    func half(_ s: CGFloat) -> CGFloat { (11 + 6.5 * sin(min(s * 1.15, 1) * .pi * 0.62)) * plumpness }

    func at(_ s: CGFloat, across: CGFloat = 0) -> CGPoint {
        let at = min(max(s, 0), 1) * CGFloat(spine.count - 1), i = min(Int(at), spine.count - 2), t = at - CGFloat(i)
        let a = spine[i], b = spine[i + 1], w = half(s) * across
        let heading = a.heading + (b.heading - a.heading) * t
        return CGPoint(x: a.point.x + (b.point.x - a.point.x) * t + cos(heading) * w,
                       y: a.point.y + (b.point.y - a.point.y) * t - sin(heading) * w)
    }

    func place(_ s: CGFloat) -> CGAffineTransform {
        let i = min(Int(min(max(s, 0), 1) * CGFloat(spine.count - 1)), spine.count - 1), p = at(s)
        return CGAffineTransform(translationX: p.x, y: p.y).rotated(by: -spine[i].heading)
    }

    /// Between two points along it and two across it, in short pieces: a tight
    /// curl can't cross its own outline.
    func bands(_ from: CGFloat, _ to: CGFloat, _ left: CGFloat = -1, _ right: CGFloat = 1) -> [CGPath] {
        let count = max(Int(((to - from) * 12).rounded(.up)), 1), step = (to - from) / CGFloat(count)
        return (0..<count).map { i in
            let start = from + step * CGFloat(i), end = min(start + step * 1.15, to)
            let steps = (0...6).map { start + (end - start) * CGFloat($0) / 6 }
            return .polygon(steps.map { at($0, across: left) } + steps.reversed().map { at($0, across: right) })
        }
    }

    /// Rounds off the end.
    func tip(_ left: CGFloat = -1, _ right: CGFloat = 1) -> CGPath {
        let center = at(1, across: (left + right) / 2), r = half(1) * (right - left) / 2
        return .ellipse(center.x, center.y, r, r)
    }
}

extension Limb {
    /// A strip of the arm between two distances from the wrist (negative is in the paw).
    func band(_ from: CGFloat, _ to: CGFloat, _ left: CGFloat = -1, _ right: CGFloat = 1, wobble: CGFloat = 0) -> CGPath {
        let count = max(Int((to - from) / 7), 2)
        let steps = (0...count).map { from + (to - from) * CGFloat($0) / CGFloat(count) }
        return .polygon(steps.map { surface(at: $0, across: left - wobble * CGPath.noise($0 * 0.06, 1)) }
            + steps.reversed().map { surface(at: $0, across: right + wobble * CGPath.noise($0 * 0.06, 5)) })
    }

    /// The whole arm, down into the palm.
    func whole(_ left: CGFloat = -1, _ right: CGFloat = 1, wobble: CGFloat = 0) -> CGPath {
        band(-34, length, left, right, wobble: wobble)
    }

    /// Upright for something that sits on the arm, with +y toward the paw.
    func place(_ distance: CGFloat, across: CGFloat = 0) -> CGAffineTransform {
        let point = surface(at: distance, across: across)
        return CGAffineTransform(translationX: point.x, y: point.y).rotated(by: -heading(at: distance))
    }
}

// MARK: Drawing tools

extension CGPath {
    static func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil)
    }

    static func polygon(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points)
        path.closeSubpath()
        return path
    }

    static func rounded(_ corners: [CGPoint], _ radius: CGFloat) -> CGPath {
        let path = CGMutablePath(), last = corners[corners.count - 1]
        path.move(to: CGPoint(x: (last.x + corners[0].x) / 2, y: (last.y + corners[0].y) / 2))
        for (i, corner) in corners.enumerated() {
            path.addArc(tangent1End: corner, tangent2End: corners[(i + 1) % corners.count], radius: radius)
        }
        path.closeSubpath()
        return path
    }

    static func line(_ from: CGPoint, _ to: CGPoint) -> CGPath {
        let path = CGMutablePath()
        path.move(to: from)
        path.addLine(to: to)
        return path
    }

    static func curve(_ from: CGPoint, _ control: CGPoint, _ to: CGPoint) -> CGPath {
        let path = CGMutablePath()
        path.move(to: from)
        path.addQuadCurve(to: to, control: control)
        return path
    }

    /// Symmetrical, from the top down one side: each step is an end point and its two controls.
    static func mirrored(top: CGFloat, _ steps: [(CGPoint, CGPoint, CGPoint)]) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: top))
        for (c1, c2, end) in steps { path.addCurve(to: end, control1: c1, control2: c2) }
        func flip(_ p: CGPoint) -> CGPoint { CGPoint(x: -p.x, y: p.y) }
        for (i, step) in steps.enumerated().reversed() {
            let end = i == 0 ? CGPoint(x: 0, y: top) : steps[i - 1].2
            path.addCurve(to: flip(end), control1: flip(step.1), control2: flip(step.0))
        }
        path.closeSubpath()
        return path
    }

    func stroked(_ width: CGFloat, cap: CGLineCap = .round) -> CGPath {
        copy(strokingWithWidth: width, lineCap: cap, lineJoin: .round, miterLimit: 1)
    }

    func dashed(_ width: CGFloat, _ on: CGFloat, _ off: CGFloat) -> CGPath {
        copy(dashingWithPhase: 0, lengths: [on, off]).stroked(width)
    }

    func placed(_ transform: CGAffineTransform) -> CGPath {
        var transform = transform
        return copy(using: &transform) ?? self
    }

    /// A stroke of a brush: thin where it starts and ends.
    static func brush(_ from: CGPoint, _ control: CGPoint, _ to: CGPoint, _ width: CGFloat, ends: CGFloat = 0.35) -> CGPath {
        var left: [CGPoint] = [], right: [CGPoint] = []
        for i in 0...16 {
            let t = CGFloat(i) / 16, u = 1 - t
            let p = CGPoint(x: u*u*from.x + 2*u*t*control.x + t*t*to.x, y: u*u*from.y + 2*u*t*control.y + t*t*to.y)
            let dx = u * (control.x - from.x) + t * (to.x - control.x), dy = u * (control.y - from.y) + t * (to.y - control.y)
            let length = max(hypot(dx, dy), 0.001), half = width / 2 * (ends + (1 - ends) * sin(t * .pi))
            left.append(CGPoint(x: p.x - dy / length * half, y: p.y + dx / length * half))
            right.append(CGPoint(x: p.x + dy / length * half, y: p.y - dx / length * half))
        }
        let path = CGMutablePath(), r = width / 2 * ends
        path.addPath(polygon(left + right.reversed()))
        // Wound the same way as the stroke, or they would cut holes in it.
        for end in [from, to] {
            path.addPath(polygon((0..<10).map { i in
                let a = -CGFloat(i) / 10 * 2 * .pi
                return CGPoint(x: end.x + cos(a) * r, y: end.y + sin(a) * r)
            }))
        }
        return path
    }

    /// Smooth, from -1 to 1, and always the same.
    static func noise(_ x: CGFloat, _ seed: CGFloat) -> CGFloat {
        (sin(x + seed * 2.4) + sin(x * 2.3 + seed * 5.1) * 0.6 + sin(x * 0.47 + seed) * 0.8) / 2.4
    }

    /// As if drawn by hand.
    func wobbled(_ amount: CGFloat, seed: CGFloat) -> CGPath {
        let path = CGMutablePath()
        var last = CGPoint.zero
        func shift(_ p: CGPoint) -> CGPoint {
            CGPoint(x: p.x + amount * CGPath.noise(p.y * 0.09 + p.x * 0.03, seed),
                    y: p.y + amount * CGPath.noise(p.x * 0.09 - p.y * 0.03, seed + 3))
        }
        func sample(_ count: Int, _ at: (CGFloat) -> CGPoint) {
            for i in 1...count { path.addLine(to: shift(at(CGFloat(i) / CGFloat(count)))) }
        }
        applyWithBlock { element in
            let p = element.pointee.points, a = last
            switch element.pointee.type {
            case .moveToPoint:
                path.move(to: shift(p[0]))
                last = p[0]
            case .addLineToPoint:
                let b = p[0]
                sample(max(Int(hypot(b.x - a.x, b.y - a.y) / 4), 1)) { CGPoint(x: a.x + (b.x - a.x) * $0, y: a.y + (b.y - a.y) * $0) }
                last = b
            case .addQuadCurveToPoint:
                let c = p[0], b = p[1]
                sample(10) { t in
                    let u = 1 - t
                    return CGPoint(x: u*u*a.x + 2*u*t*c.x + t*t*b.x, y: u*u*a.y + 2*u*t*c.y + t*t*b.y)
                }
                last = b
            case .addCurveToPoint:
                let c = p[0], d = p[1], b = p[2]
                sample(18) { t in
                    let u = 1 - t
                    return CGPoint(x: u*u*u*a.x + 3*u*u*t*c.x + 3*u*t*t*d.x + t*t*t*b.x,
                                   y: u*u*u*a.y + 3*u*u*t*c.y + 3*u*t*t*d.y + t*t*t*b.y)
                }
                last = b
            case .closeSubpath:
                path.closeSubpath()
            @unknown default:
                break
            }
        }
        return path
    }

    /// The lines between the toes on the back of a paw, given the angles at which they run.
    static func creases(_ angles: [CGFloat], from: CGFloat, to: CGFloat) -> CGPath {
        let path = CGMutablePath()
        for a in angles { path.addPath(.line(CGPoint(x: sin(a) * from, y: cos(a) * from), CGPoint(x: sin(a) * to, y: cos(a) * to))) }
        return path
    }

    static let heart: CGPath = mirrored(top: -5, [
        (CGPoint(x: 3, y: -12), CGPoint(x: 13, y: -12), CGPoint(x: 13, y: -3)),
        (CGPoint(x: 13, y: 4), CGPoint(x: 4, y: 8), CGPoint(x: 0, y: 12)),
    ])

    /// Four points, like a glint.
    static func sparkle(_ r: CGFloat) -> CGPath {
        let path = CGMutablePath(), c = r * 0.14
        path.move(to: CGPoint(x: 0, y: -r))
        for (x, y, cx, cy) in [(r, 0, c, -c), (0, r, c, c), (-r, 0, -c, c), (0, -r, -c, -c)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            path.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: cy))
        }
        path.closeSubpath()
        return path
    }

    /// Round at the far end (+y) and pointed at the origin.
    static func petal(_ length: CGFloat, _ width: CGFloat) -> CGPath {
        mirrored(top: 0, [
            (CGPoint(x: width * 0.12, y: length * 0.22), CGPoint(x: width / 2, y: length * 0.4), CGPoint(x: width / 2, y: length * 0.68)),
            (CGPoint(x: width / 2, y: length * 0.88), CGPoint(x: width * 0.28, y: length), CGPoint(x: 0, y: length)),
        ])
    }

    /// Slightly hooked, with its root at the origin and its tip toward +y.
    static func claw(_ length: CGFloat, _ width: CGFloat) -> CGPath {
        let path = CGMutablePath(), w = width / 2
        path.move(to: CGPoint(x: -w, y: 0))
        path.addQuadCurve(to: CGPoint(x: w * 0.3, y: length), control: CGPoint(x: -w, y: length * 0.7))
        path.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w * 1.1, y: length * 0.6))
        path.closeSubpath()
        return path
    }

    /// What an unamused lid leaves of an eye: everything below a line that slopes toward the nose.
    func lowered(_ side: CGFloat, x: CGFloat, y: CGFloat, slope: CGFloat = 0.16) -> CGPath {
        intersection(.polygon([CGPoint(x: x - 40, y: y - 40 * slope * -side), CGPoint(x: x + 40, y: y + 40 * slope * -side),
                               CGPoint(x: x + 40, y: y + 80), CGPoint(x: x - 40, y: y + 80)]))
    }

    /// Pointed at both ends, from the origin toward +y.
    static func leaf(_ length: CGFloat, _ width: CGFloat) -> CGPath {
        mirrored(top: 0, [(CGPoint(x: width * 0.66, y: length * 0.28), CGPoint(x: width * 0.66, y: length * 0.72), CGPoint(x: 0, y: length))])
    }

    static func ring(_ count: Int, _ piece: CGPath, from: CGFloat = 0, turn: CGFloat = 0) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<count {
            path.addPath(piece, transform: CGAffineTransform(rotationAngle: turn + CGFloat(i) / CGFloat(count) * 2 * .pi).translatedBy(x: 0, y: from))
        }
        return path
    }
}
