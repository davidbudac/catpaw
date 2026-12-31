import CoreGraphics
import simd

/// Shapes that are made anew for every picture, as points: something that bends all over has no curves to keep.
/// All of them go around the same way, so that they can lie on top of each other in one path.
typealias Ring = [SIMD2<Double>]

extension CGPoint {
    init(_ p: SIMD2<Double>) { self.init(x: p.x, y: p.y) }
}

func path(_ rings: Ring...) -> CGPath { path(rings) }
func path(_ rings: [Ring]) -> CGPath {
    let path = CGMutablePath()
    for ring in rings where ring.count > 2 {
        path.addLines(between: ring.map { CGPoint($0) })
        path.closeSubpath()
    }
    return path
}

/// A line that is open at both ends, as wide as a rim.
func line(_ points: Ring) -> CGPath {
    let path = CGMutablePath()
    guard points.count > 1 else { return path }
    path.addLines(between: points.map { CGPoint($0) })
    return path.copy(strokingWithWidth: Sketch.outline * 2, lineCap: .butt, lineJoin: .round, miterLimit: 1)
}

func oval(_ center: SIMD2<Double>, _ rx: Double, _ ry: Double, turned: Double = 0) -> Ring {
    let c = cos(turned), s = sin(turned)
    return (0..<40).map { i in
        let a = Double(i) / 40 * 2 * .pi, x = cos(a) * rx, y = sin(a) * ry
        return center + SIMD2(x * c - y * s, x * s + y * c)
    }
}

/// Everything but these, moved a little: what is left of them, painted on nothing but themselves, is their shadow.
func everythingBut(_ rings: [Ring], movedBy x: Double, _ y: Double) -> CGPath {
    let far = 700.0, off = SIMD2(x, y)
    return path([[SIMD2(-far, -far), SIMD2(far, -far), SIMD2(far, far), SIMD2(-far, far)]] + rings.map { $0.reversed().map { $0 + off } })
}

/// The edges of something long and round, on either side of a line through its middle.
struct Hose {
    let middle: Ring, left: Ring, right: Ring

    init(_ middle: Ring, _ half: (Int) -> Double) {
        self.middle = middle
        var left: Ring = [], right: Ring = []
        let last = middle.count - 1
        for (i, p) in middle.enumerated() {
            let along = middle[min(i + 1, last)] - middle[max(i - 1, 0)], n = max(simd_length(along), 0.001), h = half(i)
            let out = SIMD2(along.y, -along.x) * (h / n)
            left.append(p + out)
            right.append(p - out)
        }
        (self.left, self.right) = (left, right)
    }

    var outline: Ring { left + right.reversed() }

    /// All of it. Where it turns sharper than it is thick, its outline would cross itself and leave a hole:
    /// there it is made of pieces.
    var solid: [Ring] {
        let pairs = zip(middle.indices, middle.indices.dropFirst())
        let isFolded = pairs.contains { a, b in
            let along = middle[b] - middle[a]
            return ((left[b] - left[a]) * along).sum() < 0 || ((right[b] - right[a]) * along).sum() < 0
        }
        guard isFolded else { return [outline] }
        return pairs.map { a, b -> Ring in
            let piece = [left[a], left[b], right[b], right[a]], p = left[b] - right[a], q = right[b] - left[a]
            // The same way around as everything else
            return p.x * q.y - p.y * q.x < 0 ? piece.reversed() : piece
        } + middle.indices.map { i in
            let r = simd_distance(left[i], middle[i])
            return oval(middle[i], r, r)
        }
    }

    /// A strip along the sides that face `way`; `inset` is how much of the way to the middle.
    func side(facing way: SIMD2<Double>, inset: Double) -> CGPath {
        path([left, right].enumerated().map { i, edge in
            let outer = zip(edge, middle).map { $1 + ($0 - $1) * 1.15 }
            let inner = zip(edge, middle).map { e, p -> SIMD2<Double> in
                let out = e - p
                return p + out * (1 - inset * max((out * way).sum() / max(simd_length(out), 0.01), 0))
            }
            return i == 0 ? outer + inner.reversed() : inner + outer.reversed()
        })
    }
}

/// The outline of a heap of discs, all squashed the same way. Worked out arc by arc: a cat has no corners.
struct Heap {
    private(set) var discs: [(center: SIMD2<Double>, radius: Double)] = []
    /// How high they are, for how wide.
    let squash: Double

    init(squash: Double) { self.squash = squash }

    mutating func add(_ center: SIMD2<Double>, _ radius: Double) { discs.append((SIMD2(center.x, center.y / squash), radius)) }

    func outline(grownBy extra: Double = 0) -> [Ring] {
        let discs = discs.map { (center: $0.center, radius: $0.radius + extra) }
        var arcs: [(center: SIMD2<Double>, radius: Double, from: Double, to: Double)] = []
        for (i, disc) in discs.enumerated() {
            var covered: [(from: Double, to: Double)] = [], isHidden = false
            for (j, other) in discs.enumerated() where j != i {
                let away = other.center - disc.center, d = simd_length(away)
                if d + disc.radius <= other.radius, d + other.radius > disc.radius || j < i {
                    isHidden = true
                    break
                }
                guard d < disc.radius + other.radius, d + other.radius > disc.radius, d > 1e-9 else { continue }
                let cosine = (disc.radius * disc.radius + d * d - other.radius * other.radius) / (2 * disc.radius * d), half = acos(min(max(cosine, -1), 1))
                var from = (atan2(away.y, away.x) - half).truncatingRemainder(dividingBy: 2 * .pi)
                if from < 0 { from += 2 * .pi }
                covered.append((from, from + 2 * half))
            }
            guard !isHidden else { continue }
            guard let first = covered.min(by: { $0.from < $1.from }) else {
                arcs.append((disc.center, disc.radius, 0, 2 * .pi))
                continue
            }
            // Once around from where something first covers it, leaving out all that is covered.
            var reach = first.to
            for next in covered.sorted(by: { $0.from < $1.from }).dropFirst() + [(first.from + 2 * .pi, 0)] {
                if next.from > reach + 1e-9 { arcs.append((disc.center, disc.radius, reach, next.from)) }
                reach = max(reach, next.to)
            }
            // Something that reaches past the start covers the beginning as well.
            let past = (covered.map(\.to).max() ?? 0) - 2 * .pi
            if past > first.from {
                arcs = arcs.compactMap { arc in
                    guard arc.center == disc.center, arc.radius == disc.radius, arc.from < past else { return arc }
                    return arc.to > past ? (arc.center, arc.radius, past, arc.to) : nil
                }
            }
        }
        return chained(arcs)
    }

    /// Where one arc ends, another begins.
    private func chained(_ arcs: [(center: SIMD2<Double>, radius: Double, from: Double, to: Double)]) -> [Ring] {
        func point(_ i: Int, _ angle: Double) -> SIMD2<Double> { arcs[i].center + SIMD2(cos(angle), sin(angle)) * arcs[i].radius }
        var left = Set(arcs.indices), rings: [Ring] = []
        while let first = left.min() {
            var ring: Ring = [], now = first
            while true {
                left.remove(now)
                let arc = arcs[now], count = max(Int(((arc.to - arc.from) / 0.13).rounded(.up)), 1)
                for k in 0...count { ring.append(point(now, arc.from + (arc.to - arc.from) * Double(k) / Double(count))) }
                let end = ring[ring.count - 1], home = simd_distance(point(first, arcs[first].from), end)
                guard let next = left.min(by: { simd_distance(point($0, arcs[$0].from), end) < simd_distance(point($1, arcs[$1].from), end) }),
                      simd_distance(point(next, arcs[next].from), end) < home else { break }
                now = next
            }
            rings.append(ring.map { SIMD2($0.x, $0.y * squash) })
        }
        return rings
    }
}

/// Drawings on top of each other, some of which only paint on what is under them.
struct Layers {
    private(set) var drawings: [Drawing] = []
    let transform: CGAffineTransform
    /// Whether more can go into the last one.
    private var isOpen = false

    init(transform: CGAffineTransform) { self.transform = transform }

    mutating func add(at place: CGAffineTransform = .identity, opacity: CGFloat = 1, _ paint: (inout Sketch) -> Void) {
        var sketch = Sketch(transform: place.concatenating(transform))
        paint(&sketch)
        guard !sketch.shapes.isEmpty else { return }
        if isOpen, opacity == 1 {
            drawings[drawings.count - 1].shapes += sketch.shapes
        } else {
            drawings.append(Drawing(shapes: sketch.shapes, lift: nil, opacity: opacity))
            isOpen = opacity == 1
        }
    }

    /// Fills a shape; whatever `paint` adds stays inside of it.
    mutating func fill(_ shape: CGPath, _ tint: Tint, at place: CGAffineTransform = .identity, _ paint: (inout Sketch) -> Void = { _ in }) {
        guard !shape.isEmpty else { return }
        var sketch = Sketch(transform: place.concatenating(transform))
        sketch.add(shape, tint)
        let clip = sketch.shapes[0].path
        paint(&sketch)
        drawings.append(Drawing(shapes: sketch.shapes, lift: nil, clip: clip))
        isOpen = false
    }
}
