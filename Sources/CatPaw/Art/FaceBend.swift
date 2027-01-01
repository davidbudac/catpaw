import CoreGraphics

/// How the head gives way to its `FaceFlex`. Everything on it goes through the
/// same few functions, so stripes and patches stay on the fur they belong to.
extension FaceArtist {
    typealias Bend = (CGPoint) -> CGPoint

    /// The front of the head bulges, most of all at the nose, and slides across
    /// the outline as it turns. The outline itself only gives at the cheeks.
    static func skin(_ p: CGPoint, _ flex: FaceFlex) -> CGPoint {
        let turn = flex.turn, side: CGFloat = p.x < 0 ? -1 : 1
        let dome = max(1 - (p.x / 76) * (p.x / 76) - (p.y / 61) * (p.y / 61), 0)
        let tip = exp(-(p.x * p.x + (p.y - 24) * (p.y - 24)) / 400)
        let cheek = 0.95 * exp(-square((abs(p.x) - 64) / 24) - square((p.y - 26) / 25))
        let pushed = max(flex.press * side, 0), other = max(-flex.press * side, 0)
        let across = turn.x * (12 * dome + 5.5 * tip) - 3.5 * flex.press * dome
            + cheek * (side * (2 * other - 12 * pushed - 1.25 * abs(turn.x)) - 3.25 * turn.x)
        let down = turn.y * (8 * dome + 3 * tip) - cheek * (7 * pushed + 5 * flex.smile + 4 * flex.cheeks)
        return CGPoint(x: p.x + across, y: p.y + down)
    }

    /// Rolls into a turn, leans into a hand, and breathes.
    static func lean(_ flex: FaceFlex) -> CGAffineTransform {
        CGAffineTransform(translationX: 5 * flex.press, y: 40).rotated(by: 0.045 * flex.turn.x + 0.05 * flex.press)
            .scaledBy(x: 1 + 0.007 * flex.breath + 0.03 * flex.fluff, y: 1 - 0.005 * flex.breath + 0.03 * flex.fluff).translatedBy(x: 0, y: -40)
    }

    /// The tip of the nose.
    static func nose(_ flex: FaceFlex) -> CGPoint { skin(CGPoint(x: 0, y: 22), flex).applying(lean(flex)) }

    /// For something that comes out of the mouth or the nose.
    static func snout(_ flex: FaceFlex) -> CGAffineTransform {
        let at = skin(CGPoint(x: 0, y: 30), flex)
        return CGAffineTransform(translationX: at.x, y: at.y - 30).concatenating(lean(flex))
    }

    /// The far end stays where it is when the head tilts.
    static func neckBend(_ pose: FacePose, _ flex: FaceFlex) -> Bend {
        let tilt = pose.tilt + 0.045 * flex.turn.x + 0.05 * flex.press
        return { p in p.applying(CGAffineTransform(rotationAngle: -0.65 * tilt * smooth((-p.y - 30) / 90))) }
    }

    /// An ear on its base at `root`, for one side. The tip trails further than the base.
    static func earBend(_ side: CGFloat, at root: CGPoint, turned: CGFloat, height: CGFloat = 44, _ flex: FaceFlex) -> Bend {
        let far = flex.turn.x * side, lag = side < 0 ? flex.ears.left : flex.ears.right
        // The back of the head goes the other way.
        let place = CGAffineTransform(translationX: -5.5 * flex.turn.x, y: -4 * flex.turn.y).scaledBy(x: side, y: 1)
            .translatedBy(x: root.x, y: root.y).rotated(by: turned + 0.3 * lag)
            .scaledBy(x: 1 - 0.12 * max(far, 0) + 0.04 * max(-far, 0), y: 1 + 0.06 * flex.turn.y)
        let pivot = CGPoint(x: -2, y: -height * 0.36)
        return { p in
            let bend = CGAffineTransform(translationX: pivot.x, y: pivot.y).rotated(by: 0.9 * lag * smooth((-p.y - 4) / height)).translatedBy(x: -pivot.x, y: -pivot.y)
            return p.applying(bend).applying(place)
        }
    }

    /// A whisker made for the right side, growing out of the skin at `root`.
    static func whiskerBend(_ side: CGFloat, from root: CGPoint, length: CGFloat, give: CGFloat, _ flex: FaceFlex) -> Bend {
        let grown = skin(CGPoint(x: root.x * side, y: root.y), flex), far = flex.turn.x * side
        let turn = min(max(side * flex.whiskers.x - give * flex.whiskers.y - 0.05 * max(flex.nose, 0) - 0.07 * flex.smile, -0.38), 0.38)
        let reach = 1 - 0.3 * max(far, 0) + 0.1 * max(-far, 0)
        return { p in
            let along = CGPoint(x: (p.x - root.x) * reach, y: p.y - root.y)
            let q = along.applying(CGAffineTransform(rotationAngle: turn * (0.4 + 0.6 * min(max(along.x / length, 0), 1))))
            return CGPoint(x: grown.x + q.x * side, y: grown.y + q.y)
        }
    }

    /// A hat sits on the crown, or on what stands up there, and is as late as the whiskers.
    static func hatPlace(_ flex: FaceFlex) -> CGAffineTransform {
        let crown = skin(CGPoint(x: 0, y: -50), flex)
        return CGAffineTransform(translationX: crown.x, y: crown.y - 8 * flex.fluff).rotated(by: 0.35 * flex.whiskers.x).translatedBy(x: 0, y: 50)
    }

    /// Sniffing, or with a finger on it.
    static func nosePlace(_ flex: FaceFlex) -> CGAffineTransform {
        let up = max(flex.nose, 0), flat = min(max(-flex.nose, 0), 0.9)
        return CGAffineTransform(translationX: 0, y: 20 - 1.3 * up).scaledBy(x: 1 + 0.09 * up + 0.22 * flat, y: 1 - 0.28 * flat).translatedBy(x: 0, y: -20)
    }

    static func mouthPlace(_ flex: FaceFlex) -> CGAffineTransform {
        CGAffineTransform(translationX: 0, y: 28 - 1.6 * flex.smile).scaledBy(x: 1 + 0.2 * flex.smile, y: 1).translatedBy(x: 0, y: -28)
    }

    static func smooth(_ x: CGFloat) -> CGFloat {
        let t = min(max(x, 0), 1)
        return t * t * (3 - 2 * t)
    }

    private static func square(_ x: CGFloat) -> CGFloat { x * x }
}

/// The lids over one eye, in the eye's own frame: x to the right on the screen,
/// y down. The eyeball behind them stays round, however little of it shows.
struct Lids {
    static let width: CGFloat = 18
    let open: CGFloat
    let tall: CGFloat
    private let left: CGFloat, right: CGFloat
    private let corner: CGFloat, arch: CGFloat, power: CGFloat

    /// `side` is where the outer corner is.
    init(open: CGFloat, content: CGFloat, side: CGFloat) {
        self.open = min(max(open, 0), 1)
        tall = 19.5 * max(open, 1)
        let k = self.open, outer = 15.5 + 2.5 * k, inner = 14.5 + 3.5 * k
        left = side < 0 ? outer : inner
        right = side < 0 ? inner : outer
        // Shut, they meet in an arc: up when content, down when merely blinking.
        corner = (1 + 4 * content) * (1 - k)
        arch = (6.5 - 16.5 * content) * (1 - k)
        power = 1 - 0.5 * k
    }

    /// How far shut lids are from the middle of the eye.
    var middle: CGFloat { corner + arch }

    private func round(_ x: CGFloat) -> CGFloat? {
        let u = x < 0 ? x / left : x / right
        return abs(u) <= 1 ? pow(1 - u * u, power) : nil
    }
    func upper(_ x: CGFloat) -> CGFloat? { round(x).map { corner + $0 * (arch - tall * open) } }
    func lower(_ x: CGFloat) -> CGFloat? { round(x).map { corner + $0 * (arch + tall * open) } }

    /// What the lids leave of an ellipse, and of another one it lies in.
    func window(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, in outer: (y: CGFloat, rx: CGFloat, ry: CGFloat)? = nil) -> CGPath {
        shape(from: x - rx, to: x + rx) { at in
            let half = ry * max(1 - (at - x) * (at - x) / (rx * rx), 0).squareRoot()
            guard let outer else { return (y - half, y + half) }
            let around = outer.ry * max(1 - at * at / (outer.rx * outer.rx), 0).squareRoot()
            return (max(y - half, outer.y - around), min(y + half, outer.y + around))
        }
    }

    /// All that shows between them.
    var opening: CGPath { shape(from: -left, to: right) { _ in (-.infinity, .infinity) } }

    /// The shadow of the upper one.
    var shadow: CGPath {
        shape(from: -left, to: right) { x in
            let top = upper(x) ?? 0
            return (top, top + 7 * (round(x) ?? 0))
        }
    }

    private func shape(from a: CGFloat, to b: CGFloat, _ span: (CGFloat) -> (CGFloat, CGFloat)) -> CGPath {
        var top: [CGPoint] = [], bottom: [CGPoint] = []
        for i in 0...22 {
            // Denser toward the ends, where it is round.
            let x = (a + b) / 2 - (b - a) / 2 * cos(.pi * CGFloat(i) / 22)
            guard let upper = upper(x), let lower = lower(x) else { continue }
            let (from, to) = span(x), (y, z) = (max(from, upper), min(to, lower))
            if y <= z { top.append(CGPoint(x: x, y: y)); bottom.append(CGPoint(x: x, y: z)) }
        }
        let path = CGMutablePath()
        guard top.count > 1 else { return path }
        path.addLines(between: top + bottom.reversed())
        path.closeSubpath()
        return path
    }

    /// The upper lid's edge: a line when shut, lashes when open.
    var lash: CGPath {
        let count = 24, thick = 5 - 1.7 * open
        let points = (0...count).map { i -> CGPoint in
            let x = (right - left) / 2 - (left + right) / 2 * cos(.pi * CGFloat(i) / CGFloat(count))
            return CGPoint(x: x, y: upper(min(max(x, -left), right)) ?? corner)
        }
        var above: [CGPoint] = [], below: [CGPoint] = []
        for i in 0...count {
            let a = points[max(i - 1, 0)], b = points[min(i + 1, count)], n = max(hypot(b.x - a.x, b.y - a.y), 0.001), p = points[i]
            let half = thick * (0.62 + 0.38 * sin(.pi * CGFloat(i) / CGFloat(count))) / 2, out = (half - 0.4) * open
            let up = CGVector(dx: (b.y - a.y) / n, dy: -(b.x - a.x) / n)
            above.append(CGPoint(x: p.x + up.dx * (out + half), y: p.y + up.dy * (out + half)))
            below.append(CGPoint(x: p.x + up.dx * (out - half), y: p.y + up.dy * (out - half)))
        }
        let path = CGMutablePath()
        path.addLines(between: above + below.reversed())
        path.closeSubpath()
        for (a, b) in [(above[0], below[0]), (above[count], below[count])] {
            path.addPath(FaceArtist.ellipse((a.x + b.x) / 2, (a.y + b.y) / 2, thick * 0.31, thick * 0.31))
        }
        return path
    }
}
