import CoreGraphics

/// A sticker of an ink drawing: white paper, a wobbly brush line, and a little
/// colour that missed the lines. The paw is seen from the back.
struct Doodle: DesignArtist {
    static let metrics = arm(wrist: 21, shoulderGain: 6, palmGain: 6)

    let ink: Tint, paper = Tint(0xFFFDF8), wash: Tint, second: Tint, blush: Tint

    init(colorway: Int) {
        (ink, wash, second, blush) = switch colorway {
        case 1: (Tint(0x2B3350), Tint(0x9DC3E6), Tint(0xF7D774), Tint(0xF79AA8))
        case 2: (Tint(0x46303A), Tint(0xF4B3C4), Tint(0xB9D9B0), Tint(0xF2788F))
        default: (Tint(0x33272A), Tint(0xFFB65C), Tint(0x6B5A5E), Tint(0xFF8F8A))
        }
    }

    /// The white edge of the sticker, and the line, are fatter copies underneath.
    private func outline(_ paths: [(CGPath, CGAffineTransform)], on canvas: inout Canvas, line: CGFloat = 6.4) {
        for (path, place) in paths { canvas.add(path.stroked(line + 9), paper, place) }
        for (path, place) in paths { canvas.add(path.stroked(line), ink, place) }
        for (path, place) in paths { canvas.add(path, paper, place) }
    }

    func drawPaw(_ pose: Pose, _ limb: Limb, on canvas: inout Canvas) {
        let paw = limb.pawTransform(pose), splay = min(max(pose.splay, -1.2), 1.3)
        let toes = [CGFloat(-1), 0, 1].map { i -> CGPath in
            let angle = i * (0.66 + 0.1 * splay), far = 21 + 3.5 * splay
            return CGPath.ellipse(sin(angle) * far * 1.12, cos(angle) * far, 16.5, 18).wobbled(1, seed: i + 4)
        }
        let palm = CGPath.ellipse(0, -2, 33, 30).wobbled(1.4, seed: 2)
        if pose.claws > 0.05 {
            for i in [CGFloat(-1), 0, 1] {
                let angle = i * (0.66 + 0.1 * splay), claw = CGPath.claw(9 + 12 * min(pose.claws, 1), 9)
                let place = CGAffineTransform(rotationAngle: -angle).translatedBy(x: 0, y: 32 + 3.5 * splay).concatenating(paw)
                canvas.add(claw.stroked(11), paper, place)
                canvas.add(claw, ink, place)
            }
        }
        let arm = limb.whole(wobble: 0.07)
        outline([(arm, .identity)] + ([palm] + toes).map { ($0, paw) }, on: &canvas)

        // Brushed-on stripes that start past one edge and never reach the other.
        for (i, distance) in stride(from: CGFloat(34), to: limb.length - 10, by: 40).enumerated() {
            let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1
            let a = limb.surface(at: distance + 5, across: 1.1 * side), b = limb.surface(at: distance, across: -0.35 * side)
            let c = limb.surface(at: distance - 7, across: 0.3 * side)
            canvas.add(.brush(a, c, b, 15, ends: 0.55), i % 3 == 2 ? second : wash)
        }
        canvas.local = paw
        for side in [CGFloat(-1), 1] {
            let x = side * (9.5 + 1.8 * splay)
            canvas.add(.brush(CGPoint(x: x * 1.12, y: 38 + 3 * splay), CGPoint(x: x * 1.05, y: 30), CGPoint(x: x * 0.86, y: 21), 4.4), ink)
        }
        canvas.add(CGPath.ellipse(-3, -4, 13, 8).wobbled(1.6, seed: 8), wash)
    }

    func drawPrint(on canvas: inout Canvas) {
        canvas.add(CGPath.ellipse(0, 0, 14, 11).wobbled(1.5, seed: 2), ink)
        for i in [CGFloat(-1), 0, 1] { canvas.add(CGPath.ellipse(17 * i, 24 - 5 * abs(i), 5.5, 7).wobbled(1, seed: i), ink) }
    }

    private static let head = CGPath.mirrored(top: -48, [
        (CGPoint(x: 40, y: -49), CGPoint(x: 70, y: -24), CGPoint(x: 71, y: 12)),
        (CGPoint(x: 72, y: 42), CGPoint(x: 42, y: 53), CGPoint(x: 0, y: 53)),
    ]).wobbled(1.1, seed: 1)
    private static let ear = CGPath.rounded([CGPoint(x: -38, y: 8), CGPoint(x: 9, y: -54), CGPoint(x: 24, y: 30)], 7).wobbled(1.2, seed: 6)
    private static let patch = CGPath.ellipse(46, -22, 37, 39).wobbled(2.5, seed: 9).intersection(head)

    func drawFace(_ head: HeadPose, on canvas: inout Canvas) {
        let ears = [CGFloat(-1), 1].map { (Self.ear, head.ear($0, base: CGPoint(x: 43, y: -24))) }
        var parts = ears
        if head.hangs { parts.insert((CGPath(rect: CGRect(x: -30, y: -190, width: 60, height: 180), transform: nil), .identity), at: 0) }
        parts.append((Self.head, .identity))
        // Jaw first, or its line would cross the chin.
        if let gape = head.gape { parts.append((CGPath.ellipse(0, 36 + 11 * gape, 24, 14 + 7 * gape), .identity)) }
        outline(parts, on: &canvas)

        for (_, ear) in ears {
            canvas.add(CGPath.leaf(36, 18).wobbled(1, seed: 3), blush, CGAffineTransform(translationX: -2, y: 4).rotated(by: .pi + 0.16).concatenating(ear))
        }
        canvas.add(Self.patch, wash)
        for (x, length) in [(-15, 15), (-3, 19), (9, 14)] as [(CGFloat, CGFloat)] {
            canvas.add(.brush(CGPoint(x: x, y: -44), CGPoint(x: x * 0.85 - 1, y: -38), CGPoint(x: x * 0.7, y: -44 + length), 5.5), ink)
        }

        for side in [CGFloat(-1), 1] {
            // Three strokes of a pencil.
            for i in 0..<3 {
                let x = side * 50 + CGFloat(i - 1) * 7
                canvas.add(.brush(CGPoint(x: x + 3, y: 21), CGPoint(x: x + 1, y: 25), CGPoint(x: x - 3, y: 31), 4.2, ends: 0.6), blush)
            }
            for (y, end) in [(12, 8), (22, 24)] as [(CGFloat, CGFloat)] {
                let whisker = CGPath.brush(CGPoint(x: 63 * side, y: y), CGPoint(x: 74 * side, y: y - 2), CGPoint(x: 87 * side, y: end), 3.4)
                canvas.add(whisker.stroked(6), paper)
                canvas.add(whisker, ink)
            }
            let x = 27 * side
            if head.isShut {
                let bend: CGFloat = head.isContent ? -11 : 11, y: CGFloat = head.isContent ? 11 : 5
                canvas.add(.brush(CGPoint(x: x - 11, y: y), CGPoint(x: x, y: y + bend), CGPoint(x: x + 11, y: y), 5, ends: 0.5), ink)
            } else {
                // The eye is all pupil, so all of it looks around.
                let size = 0.8 + 0.2 * head.face.pupil, at = CGPoint(x: x + 6 * head.gaze.x, y: 6 + 5 * head.gaze.y)
                let isCross = head.open < 0.7
                let pupil = CGPath.ellipse(at.x, at.y, 8.2 * size, isCross ? 9 : 10.5 * size * head.open).wobbled(0.7, seed: side)
                canvas.add(isCross ? pupil.lowered(side, x: x, y: 3) : pupil, ink)
                if !isCross { canvas.add(.ellipse(at.x - 2.6, at.y - 4 * head.open, 2.7, 3), paper) }
                if isCross {
                    canvas.add(.brush(CGPoint(x: x - 13, y: 3 + 2.4 * side), CGPoint(x: x, y: 1.5), CGPoint(x: x + 13, y: 3 - 2.4 * side), 4.4, ends: 0.5), ink)
                }
            }
        }
        if let gape = head.gape {
            let mouth = CGPath.ellipse(0, 31 + 12 * gape, 5 + 9 * gape, 2 + 13 * gape).wobbled(1, seed: 5)
            canvas.add(mouth, ink)
            canvas.add(CGPath.ellipse(0, 35 + 22 * gape, 3 + 8 * gape, 1 + 10 * gape).intersection(mouth), blush)
        } else {
            if head.showsTongue { canvas.add(CGPath.ellipse(1, 34, 5.5, 8).wobbled(0.8, seed: 2), blush) }
            for side in [CGFloat(-1), 1] {
                canvas.add(.brush(CGPoint(x: 0, y: 25), CGPoint(x: 3 * side, y: 34), CGPoint(x: 10.5 * side, y: 27), 3.6, ends: 0.55), ink)
            }
        }
        canvas.add(CGPath.rounded([CGPoint(x: -6.5, y: 17), CGPoint(x: 6.5, y: 17), CGPoint(x: 0, y: 25)], 2.6).wobbled(0.5, seed: 1), ink)
    }

    func drawTail(_ tail: TailLine, on canvas: inout Canvas) {
        let body = tail.bands(0, 1, -0.8, 0.8) + [tail.tip(-0.8, 0.8)]
        for path in body { canvas.add(path.stroked(15.4), paper) }
        for path in body { canvas.add(path.stroked(6.4), ink) }
        for path in body { canvas.add(path, paper) }
        for (i, s) in ([0.24, 0.42, 0.6] as [CGFloat]).enumerated() {
            let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1
            canvas.add(.brush(tail.at(s, across: 0.95 * side), tail.at(s + 0.04, across: 0), tail.at(s + 0.02, across: -0.45 * side), 13, ends: 0.55), wash)
        }
        for path in tail.bands(0.8, 1, -0.7, 0.7) + [tail.tip(-0.7, 0.7)] { canvas.add(path, wash) }
    }
}
