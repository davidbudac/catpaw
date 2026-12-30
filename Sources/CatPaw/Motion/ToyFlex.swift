import CoreGraphics
import simd

/// How something small gives way as it is dragged about: its loose end, if it
/// has one, stays behind. It only follows, like `PawFlex`.
struct ToyFlex {
    /// The part that hangs loose, before the toy is turned or placed.
    struct End {
        /// Where it starts to bend, and which way it points from there.
        let root: CGPoint, way: SIMD2<Double>
        /// It bends over this much of it, and keeps its shape beyond.
        let length: Double
        /// How far it gives way, in radians.
        let give: Double

        init(_ x: Double, _ y: Double, toward way: SIMD2<Double>, length: Double, give: Double) {
            (root, self.way, self.length, self.give) = (CGPoint(x: x, y: y), simd_normalize(way), length, give)
        }
    }

    private(set) var end: End?
    /// How far the loose end has bent, in radians, clockwise.
    private(set) var bend = 0.0
    /// How far the whole has turned, on top of how it lies.
    private(set) var swing = 0.0
    /// It is this much larger than life.
    private(set) var size = 1.0

    private var value = SIMD8<Double>.zero, speed = SIMD8<Double>.zero
    private var last: CGPoint?
    private var wasFalling = false

    init(_ end: End?) { self.end = end }

    /// - Parameters:
    ///   - spot: where it is now, in the perch's frame.
    ///   - angle: how it is turned there.
    mutating func step(_ dt: Double, at spot: CGPoint, angle: Double, isFalling: Bool = false) {
        guard dt > 0 else { return }
        let before = last ?? spot
        last = spot
        let velocity = SIMD2(spot.x - before.x, spot.y - before.y) / dt, fast = simd_length(velocity)
        var target = SIMD8<Double>.zero
        if fast > 1 {
            let drag = fast / (fast * fast + 160 * 160).squareRoot()
            let behind = SIMD2(-velocity.x * cos(angle) - velocity.y * sin(angle), velocity.x * sin(angle) - velocity.y * cos(angle)) / fast
            if let end { target[0] = end.give * drag * (end.way.x * behind.y - end.way.y * behind.x) }
            target[1] = -0.16 * drag * velocity.x / fast
        }
        if wasFalling, !isFalling {
            // Down with a bump. A fish would flop.
            speed[0] += 14 * (end?.give ?? 0)
            speed[2] -= 5
        }
        wasFalling = isFalling
        let count = max(Int((dt / PerformancePlayer.timeStep).rounded()), 1)
        for _ in 0..<count {
            Spring(response: 0.3, damping: 0.3).step(&value, &speed, toward: target, agility: SIMD8(1, 1.2, 1.3, 1, 1, 1, 1, 1), dt: dt / Double(count))
        }
        // Straight by the time it is under the edge, or it would still show when the paw has gone.
        let room = min(max(spot.y / 50, 0), 1)
        (bend, swing, size) = (min(max(value[0], -1.3), 1.3) * room, value[1] * room, 1 + value[2] * room)
    }

    /// The rest of it, if the loose end is drawn by itself.
    var body: ToyFlex {
        var body = self
        body.end = nil
        return body
    }

    /// Bends the loose end of anything drawn in the toy's own frame.
    func bent(_ p: CGPoint) -> CGPoint {
        guard let end else { return p }
        let along = (Double(p.x - end.root.x) * end.way.x + Double(p.y - end.root.y) * end.way.y) / end.length
        guard along > 0 else { return p }
        return p.applying(CGAffineTransform(translationX: end.root.x, y: end.root.y).rotated(by: bend * sin(min(along, 1) * .pi / 2)).translatedBy(x: -end.root.x, y: -end.root.y))
    }
}

extension Gift {
    /// Most of them are as stiff as they look.
    var end: ToyFlex.End? {
        switch self {
        case .mouse: ToyFlex.End(12, 6, toward: SIMD2(15, -14), length: 12, give: 1.1)
        // By the quill, and by the stem.
        case .feather: ToyFlex.End(-13, 14, toward: SIMD2(35, -39), length: 52, give: 0.7)
        case .leaf: ToyFlex.End(0, 17, toward: SIMD2(0, -1), length: 42, give: 0.6)
        case .button, .shell, .acorn, .bottleCap, .key: nil
        }
    }
}
