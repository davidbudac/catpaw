@_exported import WASILibc

// The part of CoreGraphics that the cat is made of. Same names, same meaning.

public typealias CGFloat = Double

public struct CGPoint: Equatable, Hashable, Sendable {
    public var x, y: Double
    public static let zero = CGPoint(x: 0, y: 0)
    @inlinable public init(x: Double, y: Double) { self.x = x; self.y = y }
    @inlinable public init(x: Int, y: Int) { self.x = Double(x); self.y = Double(y) }
    @inlinable public init() { x = 0; y = 0 }
    @inlinable public func applying(_ t: CGAffineTransform) -> CGPoint {
        CGPoint(x: t.a * x + t.c * y + t.tx, y: t.b * x + t.d * y + t.ty)
    }
}

public struct CGVector: Equatable, Sendable {
    public var dx, dy: Double
    public static let zero = CGVector(dx: 0, dy: 0)
    public init(dx: Double, dy: Double) { self.dx = dx; self.dy = dy }
}

public struct CGSize: Equatable, Sendable {
    public var width, height: Double
    public static let zero = CGSize(width: 0, height: 0)
    public init(width: Double, height: Double) { self.width = width; self.height = height }
}

public struct CGRect: Equatable, Sendable {
    public var origin: CGPoint
    public var size: CGSize
    public static let zero = CGRect(x: 0, y: 0, width: 0, height: 0)
    public static let null = CGRect(x: .infinity, y: .infinity, width: 0, height: 0)

    public init(x: Double, y: Double, width: Double, height: Double) {
        origin = CGPoint(x: x, y: y)
        size = CGSize(width: width, height: height)
    }
    public init(origin: CGPoint, size: CGSize) { self.origin = origin; self.size = size }
    init(from a: CGPoint, to b: CGPoint) { self.init(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y) }

    public var isNull: Bool { origin.x == .infinity }
    public var isEmpty: Bool { isNull || width == 0 || height == 0 }
    public var width: Double { abs(size.width) }
    public var height: Double { abs(size.height) }
    public var minX: Double { min(origin.x, origin.x + size.width) }
    public var maxX: Double { max(origin.x, origin.x + size.width) }
    public var minY: Double { min(origin.y, origin.y + size.height) }
    public var maxY: Double { max(origin.y, origin.y + size.height) }
    public var midX: Double { origin.x + size.width / 2 }
    public var midY: Double { origin.y + size.height / 2 }

    public func contains(_ p: CGPoint) -> Bool { !isNull && p.x >= minX && p.x < maxX && p.y >= minY && p.y < maxY }
    public func insetBy(dx: Double, dy: Double) -> CGRect {
        CGRect(x: minX + dx, y: minY + dy, width: width - 2 * dx, height: height - 2 * dy)
    }
    public func offsetBy(dx: Double, dy: Double) -> CGRect { CGRect(x: minX + dx, y: minY + dy, width: width, height: height) }
    public func union(_ o: CGRect) -> CGRect {
        if isNull { return o }
        if o.isNull { return self }
        return CGRect(from: CGPoint(x: min(minX, o.minX), y: min(minY, o.minY)), to: CGPoint(x: max(maxX, o.maxX), y: max(maxY, o.maxY)))
    }
    public func intersection(_ o: CGRect) -> CGRect {
        let a = CGPoint(x: max(minX, o.minX), y: max(minY, o.minY)), b = CGPoint(x: min(maxX, o.maxX), y: min(maxY, o.maxY))
        return a.x > b.x || a.y > b.y ? .null : CGRect(from: a, to: b)
    }
    public func intersects(_ o: CGRect) -> Bool { !intersection(o).isNull }
    public var integral: CGRect {
        isNull ? self : CGRect(from: CGPoint(x: floor(minX), y: floor(minY)), to: CGPoint(x: ceil(maxX), y: ceil(maxY)))
    }
    public func applying(_ t: CGAffineTransform) -> CGRect {
        let corners = [CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: minY), CGPoint(x: minX, y: maxY), CGPoint(x: maxX, y: maxY)].map { $0.applying(t) }
        return CGRect(from: CGPoint(x: corners.map(\.x).min()!, y: corners.map(\.y).min()!), to: CGPoint(x: corners.map(\.x).max()!, y: corners.map(\.y).max()!))
    }
}

public struct CGAffineTransform: Equatable, Sendable {
    public var a, b, c, d, tx, ty: Double
    public static let identity = CGAffineTransform(a: 1, b: 0, c: 0, d: 1, tx: 0, ty: 0)

    @inlinable public init(a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double) {
        (self.a, self.b, self.c, self.d, self.tx, self.ty) = (a, b, c, d, tx, ty)
    }
    public init(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ tx: Double, _ ty: Double) { self.init(a: a, b: b, c: c, d: d, tx: tx, ty: ty) }
    public init(translationX x: Double, y: Double) { self.init(a: 1, b: 0, c: 0, d: 1, tx: x, ty: y) }
    public init(scaleX x: Double, y: Double) { self.init(a: x, b: 0, c: 0, d: y, tx: 0, ty: 0) }
    public init(rotationAngle r: Double) { self.init(a: cos(r), b: sin(r), c: -sin(r), d: cos(r), tx: 0, ty: 0) }

    /// This one first, then `o`.
    @inlinable public func concatenating(_ o: CGAffineTransform) -> CGAffineTransform {
        CGAffineTransform(a: a * o.a + b * o.c, b: a * o.b + b * o.d, c: c * o.a + d * o.c, d: c * o.b + d * o.d,
                          tx: tx * o.a + ty * o.c + o.tx, ty: tx * o.b + ty * o.d + o.ty)
    }
    public func translatedBy(x: Double, y: Double) -> CGAffineTransform { CGAffineTransform(translationX: x, y: y).concatenating(self) }
    public func scaledBy(x: Double, y: Double) -> CGAffineTransform { CGAffineTransform(scaleX: x, y: y).concatenating(self) }
    public func rotated(by r: Double) -> CGAffineTransform { CGAffineTransform(rotationAngle: r).concatenating(self) }
    public func inverted() -> CGAffineTransform {
        let n = a * d - b * c
        guard n != 0 else { return self }
        return CGAffineTransform(a: d / n, b: -b / n, c: -c / n, d: a / n, tx: (c * ty - d * tx) / n, ty: (b * tx - a * ty) / n)
    }
}

public struct CGColor { public init(srgbRed: Double, green: Double, blue: Double, alpha: Double) {} }

// MARK: simd

public func simd_length(_ v: SIMD2<Double>) -> Double { (v * v).sum().squareRoot() }
public func simd_length(_ v: SIMD3<Double>) -> Double { (v * v).sum().squareRoot() }
public func simd_normalize(_ v: SIMD2<Double>) -> SIMD2<Double> { v / simd_length(v) }
public func simd_normalize(_ v: SIMD3<Double>) -> SIMD3<Double> { v / simd_length(v) }
public func simd_distance(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Double { simd_length(a - b) }
public func simd_mix(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ t: SIMD2<Double>) -> SIMD2<Double> { a + (b - a) * t }
public func simd_max(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> SIMD2<Double> { pointwiseMax(a, b) }
public func simd_clamp(_ v: SIMD2<Double>, _ low: SIMD2<Double>, _ high: SIMD2<Double>) -> SIMD2<Double> { v.clamped(lowerBound: low, upperBound: high) }
public func simd_cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> {
    SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

public struct simd_quatd: Equatable, Sendable {
    var v: SIMD3<Double>, w: Double
    public init(angle: Double, axis: SIMD3<Double>) { v = axis * sin(angle / 2); w = cos(angle / 2) }
    init(v: SIMD3<Double>, w: Double) { self.v = v; self.w = w }
    public func act(_ p: SIMD3<Double>) -> SIMD3<Double> {
        let t = 2 * simd_cross(v, p)
        return p + w * t + simd_cross(v, t)
    }
    public static func * (p: simd_quatd, q: simd_quatd) -> simd_quatd {
        simd_quatd(v: p.w * q.v + q.w * p.v + simd_cross(p.v, q.v), w: p.w * q.w - (p.v * q.v).sum())
    }
}
public func simd_normalize(_ q: simd_quatd) -> simd_quatd {
    let n = ((q.v * q.v).sum() + q.w * q.w).squareRoot()
    return simd_quatd(v: q.v / n, w: q.w / n)
}
