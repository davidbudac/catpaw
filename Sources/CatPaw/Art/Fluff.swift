import CoreGraphics

/// Fur that stands on end, each lock its own way. `FaceFlex.fluff` is how far: 0 is well combed.
extension FaceArtist {
    struct Lock {
        /// On the outline of the head, and which way it grows.
        let root: CGPoint, turn: CGFloat
        let length: CGFloat, width: CGFloat, bend: CGFloat
        /// How much it swings when the head shakes.
        let give: CGFloat
        /// Won't lie down with the others.
        var isStubborn = false
        var isOnChin: Bool { abs(root.x) < 34 && root.y > 0 }
    }

    /// All around the head, none of them like its neighbour.
    static let locks: [Lock] = {
        var rng = SeededGenerator(seed: 11), locks: [Lock] = []
        // A quarter of the head each: from, two controls, to.
        let quarters: [[CGPoint]] = [
            [CGPoint(x: 0, y: -59), CGPoint(x: 47, y: -59), CGPoint(x: 74, y: -24), CGPoint(x: 74, y: 14)],
            [CGPoint(x: 74, y: 14), CGPoint(x: 74, y: 43), CGPoint(x: 47, y: 57), CGPoint(x: 0, y: 57)],
            [CGPoint(x: 0, y: 57), CGPoint(x: -47, y: 57), CGPoint(x: -74, y: 43), CGPoint(x: -74, y: 14)],
            [CGPoint(x: -74, y: 14), CGPoint(x: -74, y: -24), CGPoint(x: -47, y: -59), CGPoint(x: 0, y: -59)],
        ]
        for q in quarters {
            for i in 0..<7 {
                let t = (CGFloat(i) + 0.5) / 7, u = 1 - t, (a, b, c, d) = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
                let p = CGPoint(x: a * q[0].x + b * q[1].x + c * q[2].x + d * q[3].x, y: a * q[0].y + b * q[1].y + c * q[2].y + d * q[3].y)
                let (e, f, g) = (u * u, 2 * u * t, t * t)
                let along = CGVector(dx: e * (q[1].x - q[0].x) + f * (q[2].x - q[1].x) + g * (q[3].x - q[2].x),
                                     dy: e * (q[1].y - q[0].y) + f * (q[2].y - q[1].y) + g * (q[3].y - q[2].y))
                let out = atan2(along.dy, along.dx)
                // Long and short ones take turns, and lean on each other.
                let isLong = i.isMultiple(of: 2)
                // Under the chin all to one side, or it would have a beard.
                let aside: CGFloat = .random(in: -0.42...0.42, using: &rng), isOdd = Int.random(in: 0..<3, using: &rng) == 0
                let sign: CGFloat = p.y > 46 ? -1 : isOdd == (p.x < 0) ? 1 : -1
                locks.append(Lock(root: p, turn: out + aside, length: isLong ? .random(in: 17...23, using: &rng) : .random(in: 10...15, using: &rng),
                                  width: .random(in: 19...25, using: &rng), bend: sign * .random(in: 4...10, using: &rng), give: .random(in: 0.5...1.2, using: &rng)))
            }
        }
        // And what will be left of it.
        for (x, turn, length, bend) in [(-5, -0.5, 25, -7), (2, 0.12, 33, 8), (8, 0.75, 22, 7)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            locks.append(Lock(root: CGPoint(x: x, y: -56), turn: turn, length: length, width: 12, bend: bend, give: 1, isStubborn: true))
        }
        return locks
    }()

    /// Those of the locks that `isIncluded`, in one path. Their roots are under the head.
    static func standing(_ flex: FaceFlex, where isIncluded: (Lock) -> Bool) -> CGPath {
        let path = CGMutablePath()
        for lock in locks where isIncluded(lock) {
            let up = lock.isStubborn ? min(flex.fluff * 3.6, max(flex.fluff, 1)) : flex.fluff
            guard up > 0.04 else { continue }
            let place = CGAffineTransform(translationX: lock.root.x, y: lock.root.y)
                .rotated(by: lock.turn + lock.give * min(max(1.3 * flex.whiskers.x, -0.5), 0.5)).translatedBy(x: 0, y: 4)
            path.addPath(curl(length: lock.length * up + 4, width: lock.width, bend: lock.bend * up), transform: place)
        }
        return path
    }

    /// Softer than a `tuft`: plump, with a round tip that leans over.
    private static func curl(length: CGFloat, width: CGFloat, bend: CGFloat) -> CGPath {
        let path = CGMutablePath(), r = width / 2, tip = min(1.9, length * 0.2), lean: CGFloat = bend < 0 ? -1 : 1
        path.move(to: CGPoint(x: -r, y: 3))
        let left = CGPoint(x: bend - 0.6 * tip, y: tip - length), right = CGPoint(x: bend + 0.8 * tip, y: 1.5 * tip - length)
        path.addCurve(to: left, control1: CGPoint(x: -0.95 * r, y: -0.45 * length), control2: CGPoint(x: 0.3 * (bend - r) - lean, y: -0.85 * length))
        path.addQuadCurve(to: right, control: CGPoint(x: bend + 0.6 * tip * lean, y: -length - 0.5 * tip))
        path.addCurve(to: CGPoint(x: r, y: 3), control1: CGPoint(x: 0.3 * bend + 0.45 * r, y: -0.75 * length), control2: CGPoint(x: 0.95 * r, y: -0.4 * length))
        path.closeSubpath()
        return path
    }

    /// Hairs on the face that lie across each other now.
    static let crossHairs: [CGPath] = ([
        (-31, -33, -0.9, 11), (-25, -30, 0.5, 9), (20, -37, 0.9, 11), (27, -33, -0.4, 9), (-58, 3, -2.1, 11), (-61, 12, -0.9, 9), (57, -4, 1.0, 11),
        (62, 5, 2.3, 10), (-44, 44, -2.9, 10), (-36, 46, 2.5, 9), (41, 46, 3.0, 10), (50, 41, 1.7, 9),
    ] as [(CGFloat, CGFloat, CGFloat, CGFloat)]).map { x, y, turn, length in
        var t = CGAffineTransform(translationX: x, y: y).rotated(by: turn)
        return hair(length, 2.2).copy(using: &t)!
    }

    /// How far each whisker is out of line, for the left and the right side.
    static let crooked: [(left: CGFloat, right: CGFloat)] = [(-0.34, -0.12), (0.2, 0.26), (-0.14, 0.4)]

    /// A bit of fluff that has come off, `age` seconds ago.
    static func wisp(_ i: Int, age: Double, coat: Coat, transform: CGAffineTransform) -> [PawShape] {
        let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1, row = CGFloat(i / 2)
        // Out fast, and then it takes its time coming down.
        let time = CGFloat(age), flown = 1 - exp(-5 * time), sway = sin(3.2 * time + 1.7 * CGFloat(i))
        let far: CGFloat = [52, 34, 44, 60, 38, 50][i % 6], high: CGFloat = [14, 4, 22, 8, 16, 2][i % 6]
        let out: CGFloat = 62 - 8 * row + far * flown, fall: CGFloat = (15 + 3 * row) * time * time
        let x: CGFloat = side * out + 7 * sway, y: CGFloat = 22 * row - 14 - high * flown + fall
        let turn: CGFloat = 1.3 * CGFloat(i) + 0.8 * sway + 2 * flown
        var sketch = Sketch(transform: CGAffineTransform(translationX: x, y: y).rotated(by: turn).concatenating(transform))
        let fur = coat.palette.fur, path = CGMutablePath()
        // One bent hair, or two that belong together.
        let hairs: [CGFloat] = i % 3 == 0 ? [-0.35, 0.4] : [0]
        for turn in hairs {
            path.addPath(pen(CGPoint(x: -1, y: 6), CGPoint(x: -4.5, y: -2), CGPoint(x: 4, y: -7), 3.4), transform: CGAffineTransform(rotationAngle: turn))
        }
        sketch.rim(path, fur.outline, by: 0.7)
        sketch.add(path, fur)
        return sketch.shapes
    }
}
