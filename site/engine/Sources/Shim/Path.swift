import Polygons

public enum CGPathElementType: UInt8 { case moveToPoint, addLineToPoint, addQuadCurveToPoint, addCurveToPoint, closeSubpath }
public struct CGPathElement {
    public var type: CGPathElementType
    public var points: UnsafeMutablePointer<CGPoint>
}
public enum CGLineCap { case butt, round, square }
public enum CGLineJoin { case miter, round, bevel }

/// A path, or what a pen draws along one: canvases know how to do that, so
/// strokes only become outlines when something has to be cut out of them.
public class CGPath {
    public fileprivate(set) var ops: [CGPathElementType] = []
    public fileprivate(set) var points: [CGPoint] = []
    public fileprivate(set) var pen: (width: Double, isRound: Bool)?
    private var outlined: CGPath?

    public init() {}

    fileprivate init(ops: [CGPathElementType], points: [CGPoint], pen: (width: Double, isRound: Bool)?) {
        (self.ops, self.points, self.pen) = (ops, points, pen)
    }

    public convenience init(rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) {
        self.init()
        if !rect.isNull { appendRect(rect, transform?.pointee ?? .identity) }
    }
    public convenience init(ellipseIn rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) {
        self.init()
        appendEllipse(rect, transform?.pointee ?? .identity)
    }
    public convenience init(roundedRect rect: CGRect, cornerWidth: Double, cornerHeight: Double, transform: UnsafePointer<CGAffineTransform>?) {
        self.init()
        appendRoundedRect(rect, cornerWidth, cornerHeight, transform?.pointee ?? .identity)
    }

    public var isEmpty: Bool { ops.isEmpty }

    public func copy() -> CGPath? { self }
    public func copy(using transform: UnsafePointer<CGAffineTransform>?) -> CGPath? {
        guard let t = transform?.pointee else { return self }
        return CGPath(ops: ops, points: points.map { $0.applying(t) },
                      pen: pen.map { ($0.width * abs(t.a * t.d - t.b * t.c).squareRoot(), $0.isRound) })
    }
    /// A line around a line is a wider line. It always goes under the first one, so the hole doesn't show.
    public func copy(strokingWithWidth width: Double, lineCap: CGLineCap, lineJoin: CGLineJoin, miterLimit: Double) -> CGPath {
        CGPath(ops: ops, points: points, pen: ((pen?.width ?? 0) + width, lineCap == .round))
    }

    public func applyWithBlock(_ block: (UnsafePointer<CGPathElement>) -> Void) {
        if pen != nil { return outline.applyWithBlock(block) }
        var points = points, i = 0
        points.withUnsafeMutableBufferPointer { all in
            for op in ops {
                var element = CGPathElement(type: op, points: all.baseAddress! + min(i, all.count - 1))
                block(&element)
                i += op.count
            }
        }
    }

    public var boundingBoxOfPath: CGRect {
        guard let first = points.first else { return .null }
        var low = first, high = first
        for ring in rings(tolerance: 0.2) {
            for p in ring { low = CGPoint(x: min(low.x, p.x), y: min(low.y, p.y)); high = CGPoint(x: max(high.x, p.x), y: max(high.y, p.y)) }
        }
        return CGRect(from: low, to: high).insetBy(dx: -(pen?.width ?? 0) / 2, dy: -(pen?.width ?? 0) / 2)
    }

    // MARK: Cutting and joining

    public func union(_ other: CGPath) -> CGPath { isEmpty ? other.outline : clipped(2, other) }
    public func intersection(_ other: CGPath) -> CGPath { clipped(1, other) }
    public func subtracting(_ other: CGPath) -> CGPath { clipped(3, other) }

    private var outline: CGPath {
        guard pen != nil else { return self }
        if let outlined { return outlined }
        let result = clipped(2, CGPath())
        outlined = result
        return result
    }

    private func clipped(_ operation: Int32, _ other: CGPath) -> CGPath {
        poly_clear()
        load(0)
        other.load(1)
        poly_clip(operation)
        let result = CGPath()
        for ring in 0..<poly_rings() {
            for i in 0..<poly_count(ring) {
                result.ops.append(i == 0 ? .moveToPoint : .addLineToPoint)
                result.points.append(CGPoint(x: poly_x(ring, i), y: poly_y(ring, i)))
            }
            result.ops.append(.closeSubpath)
        }
        return result
    }

    private func load(_ side: Int32) {
        for ring in rings(tolerance: 0.02) {
            for p in ring { poly_point(side, p.x, p.y) }
            poly_ring(side)
        }
        if let pen { poly_stroke(side, pen.width, pen.isRound ? 1 : 0) }
    }

    private func rings(tolerance: Double) -> [[CGPoint]] {
        var all: [[CGPoint]] = [], ring: [CGPoint] = [], i = 0
        func finish() { if !ring.isEmpty { all.append(ring) }; ring = [] }
        func cubic(_ c1: CGPoint, _ c2: CGPoint, _ end: CGPoint) {
            let a = ring.last ?? .zero
            let bend = max(hypot(a.x - 2 * c1.x + c2.x, a.y - 2 * c1.y + c2.y), hypot(c1.x - 2 * c2.x + end.x, c1.y - 2 * c2.y + end.y))
            let count = min(max(Int((0.75 * bend / tolerance).squareRoot().rounded(.up)), 1), 60)
            for n in 1...count {
                let t = Double(n) / Double(count), u = 1 - t, (i, j, k, l) = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
                ring.append(CGPoint(x: i * a.x + j * c1.x + k * c2.x + l * end.x, y: i * a.y + j * c1.y + k * c2.y + l * end.y))
            }
        }
        for op in ops {
            switch op {
            case .moveToPoint: finish(); ring = [points[i]]
            case .addLineToPoint: ring.append(points[i])
            case .addQuadCurveToPoint:
                let a = ring.last ?? .zero, c = points[i], end = points[i + 1]
                cubic(CGPoint(x: a.x + (c.x - a.x) * 2 / 3, y: a.y + (c.y - a.y) * 2 / 3), CGPoint(x: end.x + (c.x - end.x) * 2 / 3, y: end.y + (c.y - end.y) * 2 / 3), end)
            case .addCurveToPoint: cubic(points[i], points[i + 1], points[i + 2])
            case .closeSubpath:
                guard let first = ring.first else { break }
                if ring.last != first { ring.append(first) }
                finish()
                ring = [first]    // where the pen is now
            }
            i += op.count
        }
        if ring.count > 1 || ops.last != .closeSubpath { finish() }
        return all.filter { $0.count > 1 }
    }

    // MARK: Building

    fileprivate func append(_ op: CGPathElementType, _ new: CGPoint...) { ops.append(op); points += new }

    fileprivate func appendRect(_ r: CGRect, _ t: CGAffineTransform) {
        append(.moveToPoint, CGPoint(x: r.minX, y: r.minY).applying(t))
        append(.addLineToPoint, CGPoint(x: r.maxX, y: r.minY).applying(t))
        append(.addLineToPoint, CGPoint(x: r.maxX, y: r.maxY).applying(t))
        append(.addLineToPoint, CGPoint(x: r.minX, y: r.maxY).applying(t))
        append(.closeSubpath)
    }

    fileprivate static let k = 0.5522847498

    fileprivate func appendEllipse(_ r: CGRect, _ t: CGAffineTransform) {
        let rx = r.width / 2, ry = r.height / 2
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.midX + x * rx, y: r.midY + y * ry).applying(t) }
        let k = Self.k
        append(.moveToPoint, p(1, 0))
        append(.addCurveToPoint, p(1, k), p(k, 1), p(0, 1))
        append(.addCurveToPoint, p(-k, 1), p(-1, k), p(-1, 0))
        append(.addCurveToPoint, p(-1, -k), p(-k, -1), p(0, -1))
        append(.addCurveToPoint, p(k, -1), p(1, -k), p(1, 0))
        append(.closeSubpath)
    }

    fileprivate func appendRoundedRect(_ r: CGRect, _ cw: Double, _ ch: Double, _ t: CGAffineTransform) {
        let w = min(cw, r.width / 2), h = min(ch, r.height / 2), k = 1 - Self.k
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y).applying(t) }
        append(.moveToPoint, p(r.maxX, r.midY))
        append(.addLineToPoint, p(r.maxX, r.maxY - h))
        append(.addCurveToPoint, p(r.maxX, r.maxY - h * k), p(r.maxX - w * k, r.maxY), p(r.maxX - w, r.maxY))
        append(.addLineToPoint, p(r.minX + w, r.maxY))
        append(.addCurveToPoint, p(r.minX + w * k, r.maxY), p(r.minX, r.maxY - h * k), p(r.minX, r.maxY - h))
        append(.addLineToPoint, p(r.minX, r.minY + h))
        append(.addCurveToPoint, p(r.minX, r.minY + h * k), p(r.minX + w * k, r.minY), p(r.minX + w, r.minY))
        append(.addLineToPoint, p(r.maxX - w, r.minY))
        append(.addCurveToPoint, p(r.maxX - w * k, r.minY), p(r.maxX, r.minY + h * k), p(r.maxX, r.minY + h))
        append(.closeSubpath)
    }
}

extension CGPathElementType {
    public var count: Int {
        switch self {
        case .moveToPoint, .addLineToPoint: 1
        case .addQuadCurveToPoint: 2
        case .addCurveToPoint: 3
        case .closeSubpath: 0
        }
    }
}

public final class CGMutablePath: CGPath {
    public override init() { super.init() }

    public var currentPoint: CGPoint { points.last ?? .zero }
    public func move(to p: CGPoint) { append(.moveToPoint, p) }
    public func addLine(to p: CGPoint) { append(.addLineToPoint, p) }
    public func addQuadCurve(to p: CGPoint, control: CGPoint) { append(.addQuadCurveToPoint, control, p) }
    public func addCurve(to p: CGPoint, control1: CGPoint, control2: CGPoint) { append(.addCurveToPoint, control1, control2, p) }
    public func closeSubpath() { append(.closeSubpath) }
    public func addLines(between all: [CGPoint]) {
        for (i, p) in all.enumerated() { append(i == 0 ? .moveToPoint : .addLineToPoint, p) }
    }
    public func addRect(_ r: CGRect) { appendRect(r, .identity) }
    public func addEllipse(in r: CGRect, transform: CGAffineTransform = .identity) { appendEllipse(r, transform) }
    public func addRoundedRect(in r: CGRect, cornerWidth: Double, cornerHeight: Double, transform: CGAffineTransform = .identity) {
        appendRoundedRect(r, cornerWidth, cornerHeight, transform)
    }
    public func addPath(_ path: CGPath, transform t: CGAffineTransform = .identity) {
        path.applyWithBlock { element in
            let e = element.pointee
            ops.append(e.type)
            for i in 0..<e.type.count { points.append(e.points[i].applying(t)) }
        }
    }

    public func addArc(center: CGPoint, radius: Double, startAngle: Double, endAngle: Double, clockwise: Bool) {
        var sweep = endAngle - startAngle
        if clockwise { while sweep > 0 { sweep -= 2 * .pi } } else { while sweep < 0 { sweep += 2 * .pi } }
        func p(_ a: Double, _ out: Double = 0) -> CGPoint {
            CGPoint(x: center.x + radius * (cos(a) - out * sin(a)), y: center.y + radius * (sin(a) + out * cos(a)))
        }
        append(ops.isEmpty || ops.last == .closeSubpath ? .moveToPoint : .addLineToPoint, p(startAngle))
        let count = max(Int((abs(sweep) / (.pi / 2)).rounded(.up)), 1), step = sweep / Double(count), k = 4.0 / 3 * tan(step / 4)
        for n in 0..<count {
            let a = startAngle + Double(n) * step, b = a + step
            append(.addCurveToPoint, p(a, k), p(b, -k), p(b))
        }
    }

    public func addArc(tangent1End corner: CGPoint, tangent2End end: CGPoint, radius: Double) {
        let start = currentPoint
        let u = SIMD2(start.x - corner.x, start.y - corner.y), v = SIMD2(end.x - corner.x, end.y - corner.y)
        let lu = simd_length(u), lv = simd_length(v)
        guard lu > 1e-9, lv > 1e-9, radius > 0 else { return addLine(to: corner) }
        let a = u / lu, b = v / lv, cosine = min(max((a * b).sum(), -1), 1), half = acos(cosine) / 2
        guard half > 1e-6, abs(half - .pi / 2) > 1e-6 else { return addLine(to: corner) }
        let reach = radius / tan(half), sweep = .pi - 2 * half, k = 4.0 / 3 * tan(sweep / 4) * radius
        let from = CGPoint(x: corner.x + a.x * reach, y: corner.y + a.y * reach), to = CGPoint(x: corner.x + b.x * reach, y: corner.y + b.y * reach)
        addLine(to: from)
        addCurve(to: to, control1: CGPoint(x: from.x - a.x * k, y: from.y - a.y * k), control2: CGPoint(x: to.x - b.x * k, y: to.y - b.y * k))
    }
}
