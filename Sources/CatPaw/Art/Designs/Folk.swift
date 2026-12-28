import CoreGraphics

/// Painted like a wooden toy: flat colour, almond eyes, and flowers in rows.
struct Folk: DesignArtist {
    static let metrics = arm(wrist: 22, shoulderGain: 8, palmGain: 11)

    let fur: Tint, light: Tint, red: Tint, gold: Tint, leaf: Tint, dark: Tint

    init(colorway: Int) {
        (fur, light, red, gold, leaf, dark) = switch colorway {
        case 1: (Tint(0xF6EAD3), Tint(0xFFFFFF), Tint(0xD9483B), Tint(0xF0A93A), Tint(0x3E7C74), Tint(0x2B3A55))
        case 2: (Tint(0xCF4A3C), Tint(0xFBEBD0), Tint(0xF7B7A3), Tint(0xF6BE4F), Tint(0x7FB7A6), Tint(0x4A1F2B))
        default: (Tint(0x27406B), Tint(0xFBF0DC), Tint(0xEE6352), Tint(0xF6B84B), Tint(0x6FB6A2), Tint(0x15233F))
        }
    }

    /// Three petals and a heart of gold, opening toward -y.
    private func tulip(_ size: CGFloat, on canvas: inout Canvas, _ place: CGAffineTransform) {
        let place = CGAffineTransform(scaleX: size, y: size).concatenating(place)
        for side in [CGFloat(-1), 1] {
            canvas.add(.leaf(21, 9), leaf, CGAffineTransform(translationX: 0, y: 11).rotated(by: .pi + 1.15 * side).concatenating(place))
            canvas.add(.petal(21, 13), red, CGAffineTransform(translationX: 0, y: 6).rotated(by: .pi + 0.5 * side).concatenating(place))
        }
        canvas.add(.petal(21, 12), light, CGAffineTransform(translationX: 0, y: 6).rotated(by: .pi).concatenating(place))
        canvas.add(.petal(12, 6), gold, CGAffineTransform(translationX: 0, y: 4).rotated(by: .pi).concatenating(place))
        canvas.add(.ellipse(0, 8, 3.4, 3.4), gold, place)
    }

    private func rosette(_ r: CGFloat, on canvas: inout Canvas, _ place: CGAffineTransform) {
        canvas.add(.ring(8, .petal(r * 0.78, r * 0.6), from: r * 0.24), red, place)
        canvas.add(.ellipse(0, 0, r * 0.42, r * 0.42), light, place)
        canvas.add(.ellipse(0, 0, r * 0.24, r * 0.24), gold, place)
    }

    func drawPaw(_ pose: Pose, _ limb: Limb, on canvas: inout Canvas) {
        canvas.add(limb.whole(), fur)
        // An embroidered cuff, then a vine up the arm.
        canvas.add(limb.band(10, 14), gold)
        canvas.add(limb.band(17, 35), light)
        for i in -2...2 {
            let place = limb.place(26, across: CGFloat(i) * 0.4)
            canvas.add(i.isMultiple(of: 2) ? .ellipse(0, 0, 3.4, 5.4) : .ellipse(0, 0, 2.2, 2.2), i.isMultiple(of: 2) ? red : leaf, place)
        }
        canvas.add(limb.band(38, 42), gold)
        for (i, distance) in stride(from: CGFloat(68), to: limb.length, by: 52).enumerated() {
            if i.isMultiple(of: 2) { tulip(0.86, on: &canvas, limb.place(distance)) } else { rosette(13, on: &canvas, limb.place(distance)) }
            for side in [CGFloat(-1), 1] {
                canvas.add(.ellipse(0, 0, 2.4, 2.4), light, limb.place(distance + 26, across: 0.62 * side))
                canvas.add(.leaf(13, 6), leaf, limb.place(distance + 32, across: 0.1 * side).rotated(by: -0.7 * side))
            }
            canvas.add(.ellipse(0, 0, 2.8, 2.8), gold, limb.place(distance + 26))
        }

        let splay = min(max(pose.splay, -1.2), 1.3)
        canvas.local = limb.pawTransform(pose)
        let toes = [-1.05, -0.36, 0.36, 1.05].map { (angle: CGFloat) -> CGAffineTransform in
            let angle = angle * (1 + 0.14 * splay)
            return CGAffineTransform(rotationAngle: -angle).translatedBy(x: 0, y: 30 + 4 * splay)
        }
        if pose.claws > 0.05 {
            for toe in toes { canvas.add(.claw(10 + 9 * min(pose.claws, 1.1), 8), light, toe.translatedBy(x: 0, y: 8)) }
        }
        canvas.add(.ellipse(0, 0, 36, 33), fur)
        for toe in toes { canvas.add(.ellipse(0, 0, 15.5, 17), fur, toe) }
        if canvas.palmDown {
            canvas.add(CGPath.creases([-0.72, 0, 0.72], from: 26, to: 40).stroked(2.4), light)
            return rosette(17, on: &canvas, .init(translationX: 0, y: -4))
        }
        // One big flower: the toes are its outer petals.
        for toe in toes { canvas.add(.petal(20, 13.5), red, toe.translatedBy(x: 0, y: -8.5)) }
        for toe in toes { canvas.add(.petal(10, 5.5), gold, toe.translatedBy(x: 0, y: -4)) }
        canvas.add(.heart, light, CGAffineTransform(translationX: 0, y: -8).scaledBy(x: 1.45, y: 1.45))
        canvas.add(.heart, red, CGAffineTransform(translationX: 0, y: -8).scaledBy(x: 0.92, y: 0.92))
        canvas.add(.ellipse(0, -7, 3.2, 3.2), gold)
        for side in [CGFloat(-1), 1] { canvas.add(.leaf(17, 8), leaf, CGAffineTransform(translationX: 13 * side, y: -24).rotated(by: -1.05 * side)) }
    }

    func drawPrint(on canvas: inout Canvas) {
        canvas.add(.heart, red, CGAffineTransform(translationX: 0, y: -8).scaledBy(x: 1.4, y: 1.4))
        for angle in [-1.05, -0.36, 0.36, 1.05] as [CGFloat] {
            canvas.add(.petal(20, 13.5), red, CGAffineTransform(rotationAngle: -angle).translatedBy(x: 0, y: 21.5))
        }
    }

    private static let head = CGPath.mirrored(top: -50, [
        (CGPoint(x: 36, y: -50), CGPoint(x: 74, y: -38), CGPoint(x: 74, y: 2)),
        (CGPoint(x: 74, y: 36), CGPoint(x: 34, y: 58), CGPoint(x: 0, y: 58)),
    ])
    private static let ear = CGPath.rounded([CGPoint(x: -36, y: 4), CGPoint(x: 10, y: -62), CGPoint(x: 25, y: 28)], 6)
    private static let muzzle = CGPath.mirrored(top: -4, [
        (CGPoint(x: 9, y: 8), CGPoint(x: 32, y: 14), CGPoint(x: 32, y: 34)),
        (CGPoint(x: 32, y: 48), CGPoint(x: 16, y: 53), CGPoint(x: 0, y: 53)),
    ])

    func drawFace(_ head: HeadPose, on canvas: inout Canvas) {
        if head.hangs {
            canvas.add(CGPath(rect: CGRect(x: -36, y: -190, width: 72, height: 180), transform: nil), fur.darkened(by: isLight ? 0.16 : 0.4))
            for y in stride(from: CGFloat(-74), to: -190, by: -26) {
                for x in [-22, 0, 22] as [CGFloat] { canvas.add(.ellipse(x, y, 2.6, 2.6), gold) }
            }
        }
        for side in [CGFloat(-1), 1] {
            let ear = head.ear(side, base: CGPoint(x: 43, y: -26))
            canvas.add(Self.ear, fur, ear)
            let root = CGAffineTransform(translationX: -1, y: 9).rotated(by: .pi + 0.13).concatenating(ear)
            canvas.add(.leaf(53, 25), red, root)
            canvas.add(.leaf(38, 14), gold, root)
            canvas.add(.leaf(24, 7), light, root)
        }
        canvas.add(Self.head, fur)
        canvas.add(Self.muzzle, light)
        tulip(1.05, on: &canvas, CGAffineTransform(translationX: 0, y: -21))
        for side in [CGFloat(-1), 1] {
            for (x, y, r) in [(17, -40, 2.2), (28, -36, 2.6), (39, -31, 2.2)] as [(CGFloat, CGFloat, CGFloat)] { canvas.add(.ellipse(x * side, y, r, r), light) }
            rosette(12.5, on: &canvas, CGAffineTransform(translationX: 53 * side, y: 28))
            canvas.add(.leaf(15, 7), leaf, CGAffineTransform(translationX: 48 * side, y: 39).rotated(by: 0.9 * side))

            eye(side, head, on: &canvas)
            // Whiskers are rows of dots.
            for i in 0..<3 { canvas.add(.ellipse((14 + 5.5 * CGFloat(i)) * side, 32 + CGFloat(i % 2) * 4, 1.5, 1.5), dark) }
        }
        if let gape = head.gape {
            canvas.add(.ellipse(0, 35 + 12 * gape, 26, 17 + 6 * gape), light)
            let mouth = CGPath.ellipse(0, 33 + 11 * gape, 5 + 10 * gape, 2 + 13 * gape)
            canvas.add(mouth, dark)
            canvas.add(CGPath.petal(16 * gape, 15 * gape).placed(.init(translationX: 0, y: 34 + 8 * gape)).intersection(mouth), red)
        } else {
            if head.showsTongue { canvas.add(.petal(13, 10), red, .init(translationX: 0, y: 31)) }
            for side in [CGFloat(-1), 1] {
                canvas.add(.brush(CGPoint(x: 0, y: 29), CGPoint(x: 3 * side, y: 38), CGPoint(x: 11 * side, y: 33), 3.2, ends: 0.5), dark)
            }
        }
        canvas.add(.heart, red == Tint(0xF7B7A3) ? fur : red, CGAffineTransform(translationX: 0, y: 20.5).scaledBy(x: 0.68, y: 0.68))
    }

    private func eye(_ side: CGFloat, _ head: HeadPose, on canvas: inout Canvas) {
        let place = CGAffineTransform(scaleX: side, y: 1).translatedBy(x: 34, y: 5).rotated(by: -0.12)
        let lash = isLight ? dark : light
        guard !head.isShut else {
            let bend: CGFloat = head.isContent ? -15 : 13, y: CGFloat = head.isContent ? 5 : -1
            canvas.add(.brush(CGPoint(x: -16, y: y), CGPoint(x: 0, y: y + bend), CGPoint(x: 17, y: y), 5, ends: 0.3), lash, place)
            for (x, turn) in [(5, 0.3), (12, 0.8)] as [(CGFloat, CGFloat)] {
                let up: CGFloat = head.isContent ? .pi : 0
                canvas.add(.leaf(8, 4), lash, CGAffineTransform(translationX: x, y: y + bend * (0.5 - x * 0.016)).rotated(by: head.isContent ? up + turn : -turn).concatenating(place))
            }
            return
        }
        let h = 16.5 * head.open
        func almond(_ w: CGFloat, _ h: CGFloat) -> CGPath {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: -w, y: 2))
            path.addCurve(to: CGPoint(x: w, y: -4), control1: CGPoint(x: -w * 0.55, y: -h * 1.35), control2: CGPoint(x: w * 0.5, y: -h * 1.4))
            path.addCurve(to: CGPoint(x: -w, y: 2), control1: CGPoint(x: w * 0.6, y: h * 1.25), control2: CGPoint(x: -w * 0.5, y: h * 1.3))
            path.closeSubpath()
            return path
        }
        let white = almond(18, h)
        canvas.add(almond(23, h + 4.5), dark, place)
        canvas.add(white, isLight ? gold : light, place)
        let r = min(10.5 + 3 * head.face.pupil, 14.5), x = head.gaze.x * side * 4, y = -0.5 + head.gaze.y * 2.5
        canvas.add(CGPath.ellipse(x, y, r, r + 1).intersection(white), leaf, place)
        canvas.add(CGPath.ellipse(x, y, r * 0.74, r * 0.84).intersection(white), dark, place)
        canvas.add(CGPath.ellipse(x - 4 * side, y - 4.5, 3.6, 3.6).intersection(white), Tint(0xFFFFFF), place)
    }

    private var isLight: Bool { !fur.isDark && fur.g > 0.6 }

    func drawTail(_ tail: TailLine, on canvas: inout Canvas) {
        for path in tail.bands(0, 1) + [tail.tip()] { canvas.add(path, fur) }
        for s in [0.16, 0.46] as [CGFloat] {
            for path in tail.bands(s, s + 0.02) + tail.bands(s + 0.1, s + 0.12) { canvas.add(path, gold) }
            for path in tail.bands(s + 0.028, s + 0.092) { canvas.add(path, light) }
            for i in -1...1 { canvas.add(.ellipse(CGFloat(i) * 9, 0, 2.6, 3.4), i == 0 ? red : leaf, tail.place(s + 0.06)) }
        }
        rosette(9, on: &canvas, tail.place(0.37))
        // The tip is a bud.
        for path in tail.bands(0.78, 1) + [tail.tip()] { canvas.add(path, red) }
        let bud = tail.place(0.76)
        for (turn, tint) in [(-0.42, light), (0.42, light), (0, gold)] as [(CGFloat, Tint)] { canvas.add(.petal(30, 11), tint, bud.rotated(by: turn)) }
    }
}
