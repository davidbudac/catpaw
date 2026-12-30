import CoreGraphics

/// How everything is drawn: flat fills, a fine outline in a deeper shade of
/// whatever is inside it, a shadow low on the right, and light on the left.
/// Shadows and light are see-through fills, so a picture is still just a list
/// of paths.
struct Sketch {
    /// Back to front.
    private(set) var shapes: [PawShape] = []
    let transform: CGAffineTransform
    /// Bends everything from here on, before `transform` places it.
    var bend: ((CGPoint) -> CGPoint)?
    /// How far an outline sticks out.
    static let outline: CGFloat = 1.1
    /// How strong shadows and light are: 0 is a paper cut-out, 1 is nearly a toy.
    static let depth: CGFloat = 0.5

    init(transform: CGAffineTransform) { self.transform = transform }

    mutating func add(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity) {
        if let bend { return place(bent(path, local, by: bend), tint) }
        var full = local.concatenating(transform)
        if let path = path.copy(using: &full) { shapes.append(PawShape(path: path, tint: tint)) }
    }

    private mutating func place(_ path: CGPath, _ tint: Tint) {
        var full = transform
        if let path = path.copy(using: &full) { shapes.append(PawShape(path: path, tint: tint)) }
    }

    /// The shape and a rim around it. Drawn before what it goes around, only
    /// the rim shows, with no lines where two parts meet.
    mutating func rim(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity, by: CGFloat = outline) {
        if let bend {
            // Around the bent shape, so that the pen stays as thick as it is.
            let path = bent(path, local, by: bend)
            place(path, tint)
            return place(path.copy(strokingWithWidth: by * 2, lineCap: .round, lineJoin: .round, miterLimit: 1), tint)
        }
        add(path, tint, local)
        add(path.copy(strokingWithWidth: by * 2, lineCap: .round, lineJoin: .round, miterLimit: 1), tint, local)
    }

    /// The same on both sides; made for the right one.
    mutating func both(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity) {
        for side in [CGFloat(-1), 1] { add(path, tint, local.concatenating(CGAffineTransform(scaleX: side, y: 1))) }
    }

    mutating func rimBoth(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity, by: CGFloat = outline) {
        for side in [CGFloat(-1), 1] { rim(path, tint, local.concatenating(CGAffineTransform(scaleX: side, y: 1)), by: by) }
    }
}

/// A path with every point moved. Long curves are cut into short ones first,
/// without changing them, so that they bend along their whole length.
func bent(_ path: CGPath, _ local: CGAffineTransform = .identity, by bend: (CGPoint) -> CGPoint) -> CGPath {
    let out = CGMutablePath(), longest: CGFloat = 11
    var last = CGPoint.zero, start = CGPoint.zero
    func pieces(_ points: CGPoint...) -> Int {
        var length: CGFloat = 0, p = last
        for q in points { length += hypot(q.x - p.x, q.y - p.y); p = q }
        return max(Int((length / longest).rounded(.up)), 1)
    }
    func cubic(_ c1: CGPoint, _ c2: CGPoint, _ end: CGPoint) {
        let count = pieces(c1, c2, end), a = last, h = 1 / CGFloat(count)
        func point(_ t: CGFloat) -> CGPoint {
            let u = 1 - t, (i, j, k, l) = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
            return CGPoint(x: i * a.x + j * c1.x + k * c2.x + l * end.x, y: i * a.y + j * c1.y + k * c2.y + l * end.y)
        }
        /// A third of the way along the tangent of one piece.
        func slope(_ t: CGFloat) -> CGVector {
            let u = 1 - t, (i, j, k) = (u * u, 2 * u * t, t * t)
            return CGVector(dx: h * (i * (c1.x - a.x) + j * (c2.x - c1.x) + k * (end.x - c2.x)),
                            dy: h * (i * (c1.y - a.y) + j * (c2.y - c1.y) + k * (end.y - c2.y)))
        }
        for n in 0..<count {
            let t = CGFloat(n) * h, p = point(t), q = n == count - 1 ? end : point(t + h), d = slope(t), e = slope(t + h)
            out.addCurve(to: bend(q), control1: bend(CGPoint(x: p.x + d.dx, y: p.y + d.dy)), control2: bend(CGPoint(x: q.x - e.dx, y: q.y - e.dy)))
        }
        last = end
    }
    func line(_ end: CGPoint) {
        let count = pieces(end), a = last
        for n in 1...count {
            let t = CGFloat(n) / CGFloat(count)
            out.addLine(to: bend(CGPoint(x: a.x + (end.x - a.x) * t, y: a.y + (end.y - a.y) * t)))
        }
        last = end
    }
    path.applyWithBlock { element in
        let e = element.pointee
        func p(_ i: Int) -> CGPoint { e.points[i].applying(local) }
        switch e.type {
        case .moveToPoint:
            last = p(0)
            start = last
            out.move(to: bend(last))
        case .addLineToPoint: line(p(0))
        case .addQuadCurveToPoint:
            let c = p(0), end = p(1), a = last
            cubic(CGPoint(x: a.x + (c.x - a.x) * 2 / 3, y: a.y + (c.y - a.y) * 2 / 3), CGPoint(x: end.x + (c.x - end.x) * 2 / 3, y: end.y + (c.y - end.y) * 2 / 3), end)
        case .addCurveToPoint: cubic(p(0), p(1), p(2))
        case .closeSubpath:
            if hypot(last.x - start.x, last.y - start.y) > 0.01 { line(start) }
            out.closeSubpath()
        @unknown default: break
        }
    }
    return out
}

extension Tint {
    /// Plum would look like a stain on plain grey.
    private var isGrey: Bool { max(r, g, b) - min(r, g, b) < 0.02 }
    /// A deep red is dark, but a line around it is not black.
    private var isDeep: Bool { isDark && max(r, g, b) - min(r, g, b) > 0.12 }

    /// For the line around something of this colour.
    var outline: Tint {
        if isDeep { return darkened(by: 0.52) }
        if isDark { return Tint(0x15141B) }
        return isGrey ? darkened(by: 0.42).mixed(with: Tint(0x24283A), 0.25) : darkened(by: 0.4).mixed(with: Tint(0x4A2236), 0.3)
    }

    /// Falls on this colour. Nearly black on anything dark.
    var shade: Tint {
        isDeep ? Tint(0x1A0A18).faded(to: 0.24 * Sketch.depth) : isDark ? Tint(0x07060F).faded(to: 0.36 * Sketch.depth)
            : isGrey ? Tint(0x1C2338).faded(to: 0.22 * Sketch.depth) : Tint(0x6A2A55).faded(to: 0.17 * Sketch.depth)
    }

    var light: Tint { Tint(0xFFFFFF).faded(to: (isDeep ? 0.16 : isDark ? 0.09 : 0.24) * Sketch.depth) }
}

extension [PawShape] {
    /// Gives something simple an outline, a shadow and some light.
    func finished(outline: CGFloat = Sketch.outline) -> [PawShape] {
        guard let main = self.max(by: { $0.path.boundingBoxOfPath.area < $1.path.boundingBoxOfPath.area }) else { return self }
        var sketch = Sketch(transform: .identity)
        for shape in self { sketch.rim(shape.path, shape.tint.outline, by: outline) }
        let whole = reduce(CGPath(rect: .null, transform: nil)) { $0.union($1.path) }
        for shape in self { sketch.add(shape.path, shape.tint) }
        sketch.add(crescent(whole, 2, 4), main.tint.shade)
        sketch.add(crescent(whole, -1.5, -2.5), main.tint.light)
        return sketch.shapes
    }

    /// The same, given way as far as it does.
    func placed(_ transform: CGAffineTransform, _ flex: ToyFlex?) -> [PawShape] {
        guard let flex else { return placed(transform) }
        let turned = CGAffineTransform(rotationAngle: flex.swing).scaledBy(x: flex.size, y: flex.size).concatenating(transform)
        guard flex.end != nil else { return placed(turned) }
        return map { PawShape(path: bent($0.path, by: flex.bent), tint: $0.tint) }.placed(turned)
    }

    func placed(_ transform: CGAffineTransform) -> [PawShape] {
        compactMap { shape in
            var transform = transform
            return shape.path.copy(using: &transform).map { PawShape(path: $0, tint: shape.tint) }
        }
    }
}

private extension CGRect {
    var area: CGFloat { isNull ? 0 : width * height }
}

// MARK: Pen strokes

func moved(_ path: CGPath, _ x: CGFloat, _ y: CGFloat) -> CGPath {
    var t = CGAffineTransform(translationX: x, y: y)
    return path.copy(using: &t) ?? path
}

/// What is left at one side of a shape when it slides out from under itself.
func crescent(_ path: CGPath, _ x: CGFloat, _ y: CGFloat) -> CGPath { path.subtracting(moved(path, -x, -y)) }

private func curve(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, width: (CGFloat) -> CGFloat) -> CGPath {
    var left: [CGPoint] = [], right: [CGPoint] = []
    for i in 0...14 {
        let t = CGFloat(i) / 14, u = 1 - t
        let p = CGPoint(x: u*u*a.x + 2*u*t*c.x + t*t*b.x, y: u*u*a.y + 2*u*t*c.y + t*t*b.y)
        let d = CGVector(dx: u*(c.x - a.x) + t*(b.x - c.x), dy: u*(c.y - a.y) + t*(b.y - c.y)), n = max(hypot(d.dx, d.dy), 0.001), half = width(t) / 2
        left.append(CGPoint(x: p.x - d.dy / n * half, y: p.y + d.dx / n * half))
        right.append(CGPoint(x: p.x + d.dy / n * half, y: p.y - d.dx / n * half))
    }
    let path = CGMutablePath()
    path.addLines(between: left + right.reversed())
    path.closeSubpath()
    return path
}

/// Presses down in the middle. A blunt one hardly thins toward its ends.
func pen(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ width: CGFloat, isBlunt: Bool = false) -> CGPath {
    let path = curve(a, c, b) { width * (isBlunt ? 0.62 + 0.38 * sin(.pi * $0) : max(sin(.pi * $0), 0).squareRoot()) }
    guard isBlunt else { return path }
    let all = CGMutablePath(), r = width * 0.31
    all.addPath(path)
    for p in [a, b] { all.addArc(center: p, radius: r, startAngle: 0, endAngle: -2 * .pi, clockwise: true); all.closeSubpath() }
    return all
}

/// Wide where it starts, and ends in a point.
func wedge(from a: CGPoint, via c: CGPoint, to b: CGPoint, _ width: CGFloat) -> CGPath {
    curve(a, c, b) { width * (1 - $0 * $0) * (0.72 + 0.56 * $0 * (1 - $0) * 2) }
}

/// A lock of fur standing on the origin, pointing up.
func tuft(length: CGFloat, width: CGFloat, bend: CGFloat) -> CGPath {
    let path = CGMutablePath(), r = width / 2
    path.move(to: CGPoint(x: -r, y: 3))
    path.addQuadCurve(to: CGPoint(x: bend, y: -length), control: CGPoint(x: -r * 0.7, y: -length * 0.5))
    path.addQuadCurve(to: CGPoint(x: r, y: 3), control: CGPoint(x: r * 1.05, y: -length * 0.4))
    path.closeSubpath()
    return path
}

/// One stroke of the brush, from the origin up.
func hair(_ length: CGFloat, _ width: CGFloat) -> CGPath {
    wedge(from: .zero, via: CGPoint(x: -length * 0.12, y: -length * 0.5), to: CGPoint(x: length * 0.1, y: -length), width)
}

/// Something long that bends: an arm or a tail. Distances run back from its
/// end, so whatever is drawn on it stays put on the fur as it moves.
struct Tube {
    let root, end: CGFloat
    /// A point at a distance, and across from -1 (one side) to 1 (the other).
    let surface: (CGFloat, CGFloat) -> CGPoint
    /// How closely to follow it, if it isn't smooth.
    var detail = 1

    /// Which side of it is away from the light, for a drawing that is turned by `transform`.
    static func darkSide(in transform: CGAffineTransform) -> CGFloat { cos(lightAngle - atan2(transform.b, transform.a)) < 0 ? -1 : 1 }
    /// The way shadows fall on the screen.
    static let lightAngle = atan2(CGFloat(1), 0.7)

    func piece(_ from: CGFloat, _ to: CGFloat) -> CGPath {
        let count = 12 * detail, steps = (0...count).map { from + (to - from) * CGFloat($0) / CGFloat(count) }
        return polygon(steps.map { surface($0, -1) } + steps.reversed().map { surface($0, 1) })
    }

    /// Along one side, where the light doesn't reach, or where it does.
    func side(_ side: CGFloat, inset: CGFloat, from: CGFloat? = nil, to: CGFloat? = nil, isTapered: Bool = false) -> CGPath {
        let near = from ?? end, far = to ?? root
        let count = 50 * detail, steps = (0...count).map { near + (far - near) * CGFloat($0) / CGFloat(count) }
        return polygon(steps.map { surface($0, side) } + steps.reversed().map { surface($0, side * (1 - inset * min(1, ($0 - (isTapered ? near : end)) / 40))) })
    }

    /// Stripes from alternate sides, and a short one opposite.
    func bands(from first: CGFloat, every: CGFloat, thickness: CGFloat) -> [CGPath] {
        stride(from: first, to: root - 8, by: every).enumerated().flatMap { i, d -> [CGPath] in
            let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1
            return [band(d, side, reach: i % 3 == 1 ? 1.15 : 1.4, thickness), band(d + every * 0.42, -side, reach: 0.55, thickness * 0.66)]
        }
    }

    private func band(_ d: CGFloat, _ side: CGFloat, reach: CGFloat, _ thickness: CGFloat) -> CGPath {
        var upper: [CGPoint] = [], lower: [CGPoint] = []
        for k in 0...20 {
            let t = sin(CGFloat(k) / 20 * .pi / 2), across = side * (1 - reach * t), half = thickness * max(1 - t * t, 0).squareRoot()
            upper.append(surface(d - 6 * t + half, across))
            lower.append(surface(d - 6 * t - half, across))
        }
        return polygon(upper + lower.reversed())
    }

    private func polygon(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points)
        path.closeSubpath()
        return path
    }
}
