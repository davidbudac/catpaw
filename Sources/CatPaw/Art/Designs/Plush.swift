import CoreGraphics

/// Somebody sewed it: felt, running stitches, button eyes and one repair.
struct Plush: DesignArtist {
    static let metrics = arm(wrist: 23, shoulderGain: 8, palmGain: 9)

    let felt: Tint, thread: Tint, cloth: Tint, dots: Tint, accent: Tint, button: Tint, seam: Tint

    init(colorway: Int) {
        (felt, thread, cloth, dots, accent, button) = switch colorway {
        case 1: (Tint(0x8FB3C9), Tint(0xF6F4EC), Tint(0xF4D9A0), Tint(0xFFFFFF), Tint(0xE8837A), Tint(0x3A4358))
        case 2: (Tint(0xE9A0A8), Tint(0xFFF6EF), Tint(0xA9CDBF), Tint(0xFFFFFF), Tint(0xC9566B), Tint(0x4B3540))
        default: (Tint(0xDDB892), Tint(0xFFF7EA), Tint(0x8FB7A8), Tint(0xFFF7EA), Tint(0xE07A66), Tint(0x45332E))
        }
        seam = felt.darkened(by: 0.2)
    }

    func drawPaw(_ pose: Pose, _ limb: Limb, on canvas: inout Canvas) {
        let paw = limb.pawTransform(pose), splay = min(max(pose.splay, -1.2), 1.3)
        // One mitten of felt; the toes only show at its edge.
        let toes = [CGFloat(-1), 0, 1].map { i -> CGAffineTransform in
            CGAffineTransform(rotationAngle: -i * (0.74 + 0.1 * splay)).translatedBy(x: 0, y: 24 + 4 * splay)
        }
        if pose.claws > 0.05 {
            for toe in toes { canvas.add(.claw(10 + 9 * min(pose.claws, 1.1), 9), thread, toe.translatedBy(x: 0, y: 9).concatenating(paw)) }
        }
        let palm = CGPath.ellipse(0, -1, 36, 33), toe = CGPath.ellipse(0, 0, 18, 18)
        // A second layer of felt peeks out from under the first.
        canvas.add(limb.whole().stroked(4), seam)
        canvas.add(palm.stroked(4), seam, paw)
        for place in toes { canvas.add(toe.stroked(4), seam, place.concatenating(paw)) }
        canvas.add(limb.whole(), felt)
        canvas.add(palm, felt, paw)
        for place in toes { canvas.add(toe, felt, place.concatenating(paw)) }

        for distance in stride(from: CGFloat(4), to: limb.length, by: 13) {
            for side in [CGFloat(-1), 1] { canvas.add(limb.band(distance, distance + 7, side * 0.76 - 0.045, side * 0.76 + 0.045), thread) }
        }
        mend(limb, on: &canvas)

        canvas.local = paw
        // Toes on the back of a toy's paw are two long stitches.
        if canvas.palmDown { return canvas.add(CGPath.creases([-0.4, 0.4], from: 20, to: 40).stroked(2.8), thread) }
        canvas.add(.heart, accent.darkened(by: 0.2), CGAffineTransform(translationX: 0, y: -8.4).scaledBy(x: 1.68, y: 1.68))
        canvas.add(.heart, accent, CGAffineTransform(translationX: 0, y: -9).scaledBy(x: 1.56, y: 1.56))
        canvas.add(CGPath.heart.placed(CGAffineTransform(translationX: 0, y: -9).scaledBy(x: 1.16, y: 1.16)).dashed(1.8, 3.4, 4), thread)
        for place in toes {
            canvas.add(.ellipse(0, 5, 7.9, 8.5), accent.darkened(by: 0.2), place)
            canvas.add(.ellipse(0, 4.4, 7.2, 7.8), accent, place)
            // Tacked on with a cross.
            for turn in [0.78, -0.78] as [CGFloat] { canvas.add(CGPath.line(CGPoint(x: 0, y: -3), CGPoint(x: 0, y: 3)).stroked(1.7), thread, place.translatedBy(x: 0, y: 4.4).rotated(by: turn)) }
        }
    }

    /// The patch on its elbow.
    private func mend(_ limb: Limb, on canvas: inout Canvas) {
        canvas.add(limb.band(62, 102, -1.02, 0.42), cloth)
        for (distance, across) in [(70, -0.75), (70, -0.1), (82, -0.42), (82, 0.22), (94, -0.75), (94, -0.1)] as [(CGFloat, CGFloat)] {
            canvas.add(.ellipse(0, 0, 2.6, 2.6), dots, limb.place(distance, across: across))
        }
        func stitch(_ place: CGAffineTransform) { canvas.add(CGPath.line(CGPoint(x: 0, y: -4), CGPoint(x: 0, y: 4)).stroked(2.2), button, place) }
        for across in [-0.7, -0.3, 0.1] as [CGFloat] {
            stitch(limb.place(62, across: across))
            stitch(limb.place(102, across: across))
        }
        for distance in [71, 82, 93] as [CGFloat] { stitch(limb.place(distance, across: 0.42).rotated(by: .pi / 2)) }
    }

    func drawPrint(on canvas: inout Canvas) {
        canvas.add(.heart, accent, CGAffineTransform(translationX: 0, y: -9).scaledBy(x: 1.56, y: 1.56))
        for i in [CGFloat(-1), 0, 1] { canvas.add(.ellipse(0, 28, 7.2, 7.8), accent, .init(rotationAngle: -i * 0.74)) }
    }

    private static let head = CGPath.mirrored(top: -52, [
        (CGPoint(x: 46, y: -52), CGPoint(x: 73, y: -24), CGPoint(x: 73, y: 10)),
        (CGPoint(x: 73, y: 42), CGPoint(x: 44, y: 56), CGPoint(x: 0, y: 56)),
    ])
    private static let ear = CGPath.rounded([CGPoint(x: -38, y: 8), CGPoint(x: 10, y: -58), CGPoint(x: 25, y: 28)], 14)
    private static let innerEar = CGPath.rounded([CGPoint(x: -23, y: 2), CGPoint(x: 8, y: -42), CGPoint(x: 17, y: 16)], 8)
    private static let earDots = [(-8, -8), (2, -18), (5, -5), (6, -30), (-15, -1), (11, 5)]
        .map { CGPath.ellipse(CGFloat($0.0), CGFloat($0.1), 2.5, 2.5).intersection(innerEar) }
    private static let headStitches = head.placed(CGAffineTransform(scaleX: 0.9, y: 0.88)).dashed(2.5, 7, 6.5)

    func drawFace(_ head: HeadPose, on canvas: inout Canvas) {
        if head.hangs {
            let neck = CGPath(rect: CGRect(x: -36, y: -190, width: 72, height: 180), transform: nil)
            canvas.add(neck.stroked(4), seam.darkened(by: 0.12))
            canvas.add(neck, felt.darkened(by: 0.12))
            for side in [CGFloat(-1), 1] { canvas.add(CGPath.curve(CGPoint(x: 27 * side, y: -30), CGPoint(x: 27 * side, y: -100), CGPoint(x: 27 * side, y: -190)).dashed(2.5, 7, 6.5), thread) }
        }
        let ears = [CGFloat(-1), 1].map { head.ear($0, base: CGPoint(x: 44, y: -26)) }
        for ear in ears { canvas.add(Self.ear.stroked(4), seam, ear) }
        for ear in ears {
            canvas.add(Self.ear, felt, ear)
            canvas.add(Self.innerEar, cloth, ear)
            for dot in Self.earDots { canvas.add(dot, dots, ear) }
        }
        canvas.add(Self.head.stroked(4), seam)
        canvas.add(Self.head, felt)
        canvas.add(Self.headStitches, thread)
        // The seam down its forehead.
        canvas.add(CGPath.curve(CGPoint(x: 0, y: -52), CGPoint(x: 1.5, y: -35), CGPoint(x: 0, y: -14)).stroked(2), seam)
        for y in [-40, -31, -22] as [CGFloat] { canvas.add(CGPath.curve(CGPoint(x: -5, y: y), CGPoint(x: 0, y: y + 1), CGPoint(x: 5, y: y)).stroked(2.4), thread) }

        for side in [CGFloat(-1), 1] {
            canvas.add(.ellipse(50 * side, 29, 10.5, 8), accent.mixed(with: felt, 0.45))
            for i in -1...1 { canvas.add(CGPath.line(CGPoint(x: 50 * side + 5.5 * CGFloat(i) + 1.5, y: 25.5), CGPoint(x: 50 * side + 5.5 * CGFloat(i) - 1.5, y: 32.5)).stroked(1.8), accent) }
            eye(side, head, on: &canvas)
        }
        canvas.add(CGPath.ellipse(0, 31, 22, 14.5), felt.lightened(by: 0.45))
        if let gape = head.gape {
            canvas.add(.ellipse(0, 35 + 11 * gape, 24, 16.5 + 6 * gape), felt.lightened(by: 0.45))
            let mouth = CGPath.ellipse(0, 34 + 11 * gape, 5 + 9 * gape, 2 + 12 * gape)
            canvas.add(mouth, button)
            canvas.add(CGPath.ellipse(0, 37 + 21 * gape, 3 + 8 * gape, 1 + 9 * gape).intersection(mouth), accent)
        } else {
            if head.showsTongue { canvas.add(.petal(14, 11), accent, .init(translationX: 0, y: 35)) }
            canvas.add(CGPath.curve(CGPoint(x: 0, y: 26), CGPoint(x: 0, y: 30), CGPoint(x: 0, y: 34)).stroked(2.6), button)
            for side in [CGFloat(-1), 1] {
                canvas.add(CGPath.curve(CGPoint(x: 0, y: 34), CGPoint(x: 5 * side, y: 40), CGPoint(x: 11 * side, y: 34.5)).stroked(2.6), button)
            }
        }
        canvas.add(CGPath.rounded([CGPoint(x: -9.5, y: 17), CGPoint(x: 9.5, y: 17), CGPoint(x: 0, y: 27.5)], 3.4), accent)
        // Satin stitch.
        for (x, y) in [(-3.6, 21.5), (0, 24), (3.6, 21.5)] as [(CGFloat, CGFloat)] {
            canvas.add(CGPath.curve(CGPoint(x: x, y: 18.6), CGPoint(x: x, y: 20), CGPoint(x: x, y: y)).stroked(1.2), accent.lightened(by: 0.4))
        }
    }

    private func eye(_ side: CGFloat, _ head: HeadPose, on canvas: inout Canvas) {
        let x = 32 * side
        guard !head.isShut else {
            // The buttons are off: a row of stitches instead.
            let bend: CGFloat = head.isContent ? -21 : 17, y: CGFloat = head.isContent ? 11 : 2
            canvas.add(CGPath.curve(CGPoint(x: x - 15, y: y), CGPoint(x: x, y: y + bend), CGPoint(x: x + 15, y: y)).stroked(4.4), button)
            for t in [0.2, 0.5, 0.8] as [CGFloat] {
                let p = CGPoint(x: x - 15 + 30 * t, y: y + 2 * t * (1 - t) * bend)
                canvas.add(CGPath.curve(CGPoint(x: p.x + (t - 0.5) * 2, y: p.y), p, CGPoint(x: p.x + (t - 0.5) * 9, y: p.y + (head.isContent ? -7 : 7))).stroked(2.6), button)
            }
            return
        }
        let place = CGAffineTransform(translationX: x + 3.5 * head.gaze.x, y: 5 + 3 * head.gaze.y).scaledBy(x: 1, y: min(0.25 + 0.75 * head.open, 1.1))
        let r = 14.5 + 1.8 * head.face.pupil
        canvas.add(.ellipse(1, 2.4, r + 0.6, r + 0.6), seam.darkened(by: 0.15), place)
        canvas.add(.ellipse(0, 0, r, r), button, place)
        canvas.add(CGPath.ellipse(0, 0, r - 3.2, r - 3.2).stroked(1.7), button.lightened(by: 0.26), place)
        // Sewn on with a cross, which slides about: that's how it looks around.
        let look = place.translatedBy(x: 3 * head.gaze.x, y: 3 * head.gaze.y)
        for turn in [0.785, -0.785] as [CGFloat] { canvas.add(CGPath.line(CGPoint(x: 0, y: -5.4), CGPoint(x: 0, y: 5.4)).stroked(2.6), thread, look.rotated(by: turn)) }
        canvas.add(.ellipse(-r * 0.42, -r * 0.5, 4, 2.9), Tint(0xFFFFFF), place)
        if head.open < 0.75 {
            canvas.add(CGPath(rect: CGRect(x: x - 21, y: -16, width: 42, height: 10 + 12 * (0.75 - head.open)), transform: nil).intersection(.ellipse(x, 5, 20, 20)), felt)
            canvas.add(CGPath.curve(CGPoint(x: x - 17, y: -3 + 3 * side + 6 * (0.75 - head.open)), CGPoint(x: x, y: -4 + 6 * (0.75 - head.open)), CGPoint(x: x + 17, y: -3 - 3 * side + 6 * (0.75 - head.open))).stroked(3.6), button)
        }
    }

    func drawTail(_ tail: TailLine, on canvas: inout Canvas) {
        let end = [tail.tip()]
        for path in tail.bands(0, 1) + end { canvas.add(path.stroked(4), seam) }
        for path in tail.bands(0, 1) + end { canvas.add(path, felt) }
        for path in tail.bands(0.8, 1) + end { canvas.add(path, cloth) }
        for (s, x) in [(0.86, -6), (0.86, 6), (0.93, 0), (0.99, -7), (0.99, 7)] as [(CGFloat, CGFloat)] { canvas.add(.ellipse(x, 0, 2.5, 2.5), dots, tail.place(s)) }
        for i in 0..<9 {
            let s = 0.04 + CGFloat(i) * 0.082
            for side in [CGFloat(-1), 1] { for path in tail.bands(s, s + 0.042, side * 0.66 - 0.08, side * 0.66 + 0.08) { canvas.add(path, thread) } }
        }
        for x in [-10, -3.5, 3.5, 10] as [CGFloat] { canvas.add(CGPath(roundedRect: CGRect(x: x - 1.1, y: -5, width: 2.2, height: 10), cornerWidth: 1.1, cornerHeight: 1.1, transform: nil), button, tail.place(0.8)) }
    }
}
