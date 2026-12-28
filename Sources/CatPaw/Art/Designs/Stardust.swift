import CoreGraphics

/// Cut out of the night sky. Dusk at the shoulder, midnight at the toes; the
/// paw carries a moon and four stars.
struct Stardust: DesignArtist {
    static let metrics = arm(wrist: 21, shoulderGain: 9, palmGain: 12)

    let night: Tint, violet: Tint, dusk: Tint, moon: Tint, star: Tint

    init(colorway: Int) {
        (night, violet, dusk, moon, star) = switch colorway {
        case 1: (Tint(0x0E2A3F), Tint(0x1F6F78), Tint(0x8FE3B4), Tint(0xFFF3B8), Tint(0xE3FFF1))
        case 2: (Tint(0x3B1B4F), Tint(0xB0447C), Tint(0xFFB37A), Tint(0xFFF0C2), Tint(0xFFEAF1))
        default: (Tint(0x1E1B4B), Tint(0x5D3F9E), Tint(0xF09DBB), Tint(0xFFE9A8), Tint(0xF3EDFF))
        }
    }

    /// 0 is midnight, 1 is dusk.
    private func sky(_ t: CGFloat) -> Tint {
        let t = min(max(t, 0), 1)
        return t < 0.5 ? night.mixed(with: violet, t * 2) : violet.mixed(with: dusk, t * 2 - 1)
    }

    private var rim: Tint { violet.mixed(with: star, 0.62) }

    /// They twinkle as they move, each in its own time.
    private func glint(_ i: Int, _ size: CGFloat, on canvas: inout Canvas, _ place: CGAffineTransform) {
        let phase = (place.tx + place.ty) * 0.045 + CGFloat(i) * 1.9
        let r = size * (0.78 + 0.32 * sin(phase))
        if i % 3 == 0 {
            canvas.add(.sparkle(r * 2.1), i.isMultiple(of: 2) ? moon : star, CGAffineTransform(translationX: place.tx, y: place.ty))
        } else {
            canvas.add(.ellipse(0, 0, r * 0.62, r * 0.62), star, place)
        }
    }

    private static let crescent = CGPath.ellipse(0, 0, 15.5, 15.5).subtracting(.ellipse(7.5, -5, 13, 13))

    func drawPaw(_ pose: Pose, _ limb: Limb, on canvas: inout Canvas) {
        let paw = limb.pawTransform(pose), splay = min(max(pose.splay, -1.2), 1.3)
        let toes = [-1.04, -0.35, 0.35, 1.04].map { (angle: CGFloat) -> CGAffineTransform in
            let angle = angle * (1 + 0.14 * splay), far = 31.5 + 4 * splay
            return CGAffineTransform(translationX: sin(angle) * far, y: cos(angle) * far).rotated(by: -angle * 0.72).concatenating(paw)
        }
        if pose.claws > 0.05 {
            for toe in toes { canvas.add(.claw(10 + 9 * min(pose.claws, 1.1), 8), moon, toe.translatedBy(x: 0, y: 8)) }
        }
        let palm = CGPath.ellipse(0, 0, 37, 32), toe = CGPath.ellipse(0, 0, 14.8, 15.8)
        canvas.add(limb.whole().stroked(3.6), rim)
        canvas.add(palm.stroked(3.6), rim, paw)
        for place in toes { canvas.add(toe.stroked(3.6), rim, place) }

        let step: CGFloat = 5
        for from in stride(from: CGFloat(-34), to: limb.length, by: step).reversed() {
            canvas.add(limb.band(from, min(from + step + 1.5, limb.length)), sky(from / 250))
        }
        canvas.add(palm, night, paw)
        for place in toes { canvas.add(toe, night, place) }

        for (i, distance) in stride(from: CGFloat(12), to: limb.length, by: 15).enumerated() {
            glint(i, 3.1, on: &canvas, limb.place(distance, across: [0.1, -0.62, 0.55, -0.2, 0.7, -0.5, 0.28][i % 7]))
        }
        if canvas.palmDown {
            canvas.local = paw
            canvas.add(CGPath.creases([-0.7, 0, 0.7], from: 26, to: 39).stroked(2.2), rim)
            return canvas.add(.sparkle(8), moon, .init(translationX: 0, y: -4))
        }
        // Each bean has a halo.
        for (i, place) in toes.enumerated() {
            for (t, amount) in [(1, 0.35), (0.76, 0.6)] as [(CGFloat, CGFloat)] { canvas.add(.ellipse(0, 1, 9.6 * t, 10.4 * t), night.mixed(with: violet, amount), place) }
            canvas.add(.sparkle(8.4 + 0.8 * sin(CGFloat(i) * 2 + (place.tx + place.ty) * 0.05)), moon, place.translatedBy(x: 0, y: 1))
        }
        canvas.local = paw
        for (r, amount) in [(24, 0.22), (21, 0.42), (18, 0.62)] as [(CGFloat, CGFloat)] { canvas.add(.ellipse(0, -7, r, r * 0.92), night.mixed(with: violet, amount)) }
        canvas.add(Self.crescent, moon, .init(translationX: -1, y: -7))
        canvas.add(.sparkle(5), star, .init(translationX: 7, y: -10))
    }

    func drawPrint(on canvas: inout Canvas) {
        canvas.add(Self.crescent, violet, .init(translationX: -1, y: -7))
        for angle in [-1.04, -0.35, 0.35, 1.04] as [CGFloat] {
            canvas.add(.sparkle(8.4), violet, .init(translationX: sin(angle) * 32, y: cos(angle) * 32))
        }
    }

    private static let head = CGPath.mirrored(top: -55, [
        (CGPoint(x: 44, y: -55), CGPoint(x: 74, y: -26), CGPoint(x: 74, y: 11)),
        (CGPoint(x: 74, y: 41), CGPoint(x: 40, y: 57), CGPoint(x: 0, y: 57)),
    ])
    private static let ear = CGPath.rounded([CGPoint(x: -38, y: 6), CGPoint(x: 14, y: -64), CGPoint(x: 23, y: 26)], 7)
    private static let innerEar = CGPath.rounded([CGPoint(x: -21, y: 0), CGPoint(x: 10, y: -45), CGPoint(x: 15, y: 12)], 5)
    /// Horizontal slices, each reaching down over the next.
    private static let layers: [(t: CGFloat, path: CGPath)] = (0..<40).map { i in
        let t = CGFloat(i) / 39
        return (t, i == 0 ? head : head.intersection(CGPath(rect: CGRect(x: -80, y: -40 + 90 * t, width: 160, height: 120), transform: nil)))
    }

    func drawFace(_ head: HeadPose, on canvas: inout Canvas) {
        let ears = [CGFloat(-1), 1].map { head.ear($0, base: CGPoint(x: 44, y: -27)) }
        if head.hangs {
            let neck = CGPath(rect: CGRect(x: -35, y: -190, width: 70, height: 180), transform: nil)
            canvas.add(neck.stroked(3.6), rim)
            for y in stride(from: CGFloat(-190), to: -10, by: 8) {
                canvas.add(CGPath(rect: CGRect(x: -35, y: y, width: 70, height: 9), transform: nil), sky(-(y + 40) / 200).darkened(by: 0.14))
            }
            for (i, p) in [(-20, -78), (12, -92), (-6, -112), (24, -70), (4, -66)].enumerated() {
                glint(i, 2.8, on: &canvas, .init(translationX: CGFloat(p.0), y: CGFloat(p.1)))
            }
        }
        for ear in ears { canvas.add(Self.ear.stroked(3.6), rim, ear) }
        canvas.add(Self.head.stroked(3.6), rim)
        for ear in ears {
            canvas.add(Self.ear, night, ear)
            canvas.add(Self.innerEar, violet, ear)
            canvas.add(Self.innerEar, violet.mixed(with: dusk, 0.65), CGAffineTransform(translationX: 2, y: -2).scaledBy(x: 0.7, y: 0.7).concatenating(ear))
        }
        for (t, path) in Self.layers { canvas.add(path, sky(t * 0.62)) }

        for (i, (x, y, size)) in ([(-60, -8, 2.6), (-36, -38, 3), (31, -42, 2.6), (58, -18, 3.2), (-20, -47, 2.2), (47, -34, 2.2), (-51, -25, 2.2), (64, 6, 2.2)]
            as [(CGFloat, CGFloat, CGFloat)]).enumerated() {
            glint(i, size, on: &canvas, .init(translationX: x, y: y))
        }
        // A little constellation of its own, joined up.
        let points = [CGPoint(x: -17, y: -29), CGPoint(x: -8, y: -36), CGPoint(x: 1, y: -25), CGPoint(x: 11, y: -34), CGPoint(x: 19, y: -25)]
        for (a, b) in zip(points, points.dropFirst()) { canvas.add(CGPath.line(a, b).stroked(1.1), rim) }
        for (i, p) in points.enumerated() {
            canvas.add(i == 2 ? .sparkle(7.5) : .ellipse(0, 0, 2.3, 2.3), moon, .init(translationX: p.x, y: p.y))
        }

        for side in [CGFloat(-1), 1] {
            eye(side, head, on: &canvas)
            for (t, amount) in [(1, 0.35), (0.7, 0.6)] as [(CGFloat, CGFloat)] {
                canvas.add(.ellipse(53 * side, 32, 11.5 * t, 6.8 * t), violet.mixed(with: dusk, amount))
            }
            // Freckles in the shape of a small constellation.
            for (x, y) in [(47, 29), (54, 34), (60, 29)] as [(CGFloat, CGFloat)] { canvas.add(.ellipse(x * side, y, 1.5, 1.5), star) }
            for (y, end) in [(22, 17), (32, 34)] as [(CGFloat, CGFloat)] {
                let whisker = CGPath.brush(CGPoint(x: 66 * side, y: y), CGPoint(x: 77 * side, y: y - 2), CGPoint(x: 89 * side, y: end), 3.4)
                canvas.add(whisker, rim)
            }
        }
        let line = star.mixed(with: dusk, 0.2)
        if let gape = head.gape {
            let mouth = CGPath.ellipse(0, 30 + 10 * gape, 5 + 9 * gape, 2 + 13 * gape)
            canvas.add(mouth.stroked(3), violet.mixed(with: dusk, 0.35))
            canvas.add(mouth, night)
            canvas.add(CGPath.ellipse(0, 33 + 21 * gape, 3 + 8 * gape, 1 + 10 * gape).intersection(mouth), dusk)
        } else {
            if head.showsTongue { canvas.add(.ellipse(0, 34, 4.8, 6.5), dusk) }
            for side in [CGFloat(-1), 1] {
                canvas.add(.brush(CGPoint(x: 0, y: 26), CGPoint(x: 4 * side, y: 35), CGPoint(x: 10 * side, y: 28), 3, ends: 0.55), line)
            }
        }
        canvas.add(CGPath.rounded([CGPoint(x: -6.5, y: 18), CGPoint(x: 6.5, y: 18), CGPoint(x: 0, y: 25.5)], 2.6), dusk)
    }

    private func eye(_ side: CGFloat, _ head: HeadPose, on canvas: inout Canvas) {
        let place = CGAffineTransform(translationX: 33 * side, y: 6)
        guard !head.isShut else {
            // New moons.
            let up: CGFloat = head.isContent ? -1 : 1
            let lid = CGPath.brush(CGPoint(x: -15, y: head.isContent ? 5 : 0), CGPoint(x: 0, y: 5 * (1 - up) / 2 + 15 * up), CGPoint(x: 15, y: head.isContent ? 5 : 0), 7, ends: 0.15)
            return canvas.add(lid, moon, place)
        }
        let open = head.open, w: CGFloat = 17.5, h = 18.5 * open
        for (r, amount) in [(6, 0.18), (3.4, 0.36)] as [(CGFloat, CGFloat)] { canvas.add(.ellipse(0, 0, w + r, h + r), violet.mixed(with: moon, amount), place) }
        let ball = CGPath.ellipse(0, 0, w, h)
        canvas.add(ball, moon.mixed(with: dusk, 0.55), place)
        canvas.add(CGPath.ellipse(0, h * 0.24, w * 0.95, h * 0.95).intersection(ball), moon, place)
        canvas.add(CGPath.ellipse(0, h * 0.7, w * 0.75, h * 0.55).intersection(ball), moon.lightened(by: 0.55), place)
        let pw = min(13.2 * head.face.pupil, w - 2), ph = min(14.6 * head.face.pupil, 16) * open
        let x = head.gaze.x * (w - pw), y = head.gaze.y * max(h - ph, 0)
        canvas.add(.ellipse(x, y, pw, ph), night.darkened(by: 0.3), place)
        canvas.add(CGPath.ellipse(x, y + ph * 0.45, pw * 0.72, ph * 0.45).intersection(.ellipse(x, y, pw, ph)), violet, place)
        let shine = min(open, 1)
        canvas.add(.sparkle(8.5 * shine), Tint(0xFFFFFF), place.translatedBy(x: x - pw * 0.3, y: y - ph * 0.3))
        if open > 0.6 { canvas.add(.ellipse(x + pw * 0.4, y + ph * 0.38, 2.2, 2.2), star, place) }
    }

    func drawTail(_ tail: TailLine, on canvas: inout Canvas) {
        let steps = 26, end = [tail.tip()]
        for path in tail.bands(0, 1) + end { canvas.add(path.stroked(3.6), rim) }
        for i in 0..<steps {
            let s = CGFloat(i) / CGFloat(steps)
            for path in tail.bands(s, min(s + 0.05, 1)) { canvas.add(path, sky(0.95 - s * 1.1)) }
        }
        canvas.add(tail.tip(), sky(0))
        for i in 0..<9 { glint(i, 3, on: &canvas, tail.place(0.08 + CGFloat(i) * 0.085).translatedBy(x: [0, -7, 6, -3][i % 4], y: 0)) }
        for (r, amount) in [(12, 0.3), (9, 0.55)] as [(CGFloat, CGFloat)] {
            let p = tail.at(0.95)
            canvas.add(.ellipse(p.x, p.y, r, r), night.mixed(with: violet, amount))
        }
        let p = tail.at(0.95)
        canvas.add(.sparkle(13), moon, .init(translationX: p.x, y: p.y))
    }
}
