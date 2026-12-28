import CoreGraphics

/// Soft, round and nearly featureless, like something steamed. The shading is a
/// stack of slightly smaller, slightly paler copies.
struct Dumpling: DesignArtist {
    static let metrics = arm(wrist: 25, shoulderGain: 9, palmGain: 6)
    private static let levels = 14

    let deep: Tint, pale: Tint, ink: Tint, blush: Tint

    init(colorway: Int) {
        (deep, pale, ink, blush) = switch colorway {
        case 1: (Tint(0xA9CDB0), Tint(0xF1FAEC), Tint(0x3F4F48), Tint(0xF6A6A0))
        case 2: (Tint(0xB9A9E0), Tint(0xF6F0FF), Tint(0x453B63), Tint(0xF39CC0))
        default: (Tint(0xF2B9A6), Tint(0xFFF8EE), Tint(0x5A3B3A), Tint(0xF58D8D))
        }
    }

    /// Runs from 0 at the edge to 1 in the light.
    private func eachLevel(of levels: Int = levels, _ body: (CGFloat, Tint) -> Void) {
        for i in 0..<levels {
            let t = CGFloat(i) / CGFloat(levels - 1)
            body(t, deep.mixed(with: pale, 1 - (1 - t) * (1 - t)))
        }
    }

    func drawPaw(_ pose: Pose, _ limb: Limb, on canvas: inout Canvas) {
        let paw = limb.pawTransform(pose), splay = min(max(pose.splay, -1.2), 1.3)
        // Light comes from the upper left of the screen, whichever way the paw is turned.
        let light = CGVector(dx: -0.3, dy: -0.42)
        let c = paw.a / hypot(paw.a, paw.b), s = paw.b / hypot(paw.a, paw.b)
        let toward = CGVector(dx: light.dx * c + light.dy * s, dy: -light.dx * s + light.dy * c)
        let toes = [CGFloat(-1), 0, 1].map { i -> CGPoint in
            let angle = i * (0.72 + 0.1 * splay), far = 20 + 4.5 * splay
            return CGPoint(x: sin(angle) * far * 1.08, y: cos(angle) * far)
        }
        if pose.claws > 0.05 {
            for i in [CGFloat(-1), 0, 1] {
                canvas.add(.claw(10 + 9 * min(pose.claws, 1), 9), pale.mixed(with: deep, 0.25), CGAffineTransform(rotationAngle: -i * 0.72).translatedBy(x: 0, y: 29 + 5 * splay).concatenating(paw))
            }
        }
        eachLevel { t, tint in
            let size = 1 - 0.62 * t
            canvas.add(limb.whole(-1 + 0.42 * t, 1 - 1.02 * t), tint)
            canvas.add(.ellipse(toward.dx * 34 * t, toward.dy * 34 * t, 36 * size, 34 * size), tint, paw)
            for toe in toes { canvas.add(.ellipse(toe.x + toward.dx * 22 * t, toe.y + toward.dy * 22 * t, 18.5 * size, 19 * size), tint, paw) }
        }
        canvas.local = paw
        if canvas.palmDown { return canvas.add(CGPath.creases([-0.4, 0.4], from: 24, to: 35).stroked(2.6), deep) }
        // The faintest of beans.
        for (t, amount) in [(1, 0.45), (0.8, 0.62), (0.58, 0.72)] as [(CGFloat, CGFloat)] {
            let tint = pale.mixed(with: blush, amount)
            canvas.add(.ellipse(0, -5, 14.5 * t, 10.5 * t), tint)
            for toe in toes { canvas.add(.ellipse(toe.x * 1.22, toe.y * 1.1 + 1, 5.6 * t, 6.2 * t), tint) }
        }
        canvas.add(.ellipse(-5, -9, 3.4, 2), Tint(0xFFFFFF))
    }

    func drawPrint(on canvas: inout Canvas) {
        canvas.add(.ellipse(0, -5, 14.5, 10.5), blush)
        for i in [CGFloat(-1), 0, 1] { canvas.add(.ellipse(sin(i * 0.72) * 27, cos(i * 0.72) * 23, 5.6, 6.2), blush) }
    }

    private static let head = CGPath.mirrored(top: -46, [
        (CGPoint(x: 44, y: -46), CGPoint(x: 75, y: -16), CGPoint(x: 75, y: 17)),
        (CGPoint(x: 75, y: 45), CGPoint(x: 50, y: 53), CGPoint(x: 0, y: 53)),
    ])
    private static let ear = CGPath.rounded([CGPoint(x: -29, y: 10), CGPoint(x: 5, y: -45), CGPoint(x: 26, y: 22)], 11)

    func drawFace(_ head: HeadPose, on canvas: inout Canvas) {
        if head.hangs {
            eachLevel { t, tint in
                canvas.add(CGPath(rect: CGRect(x: -38 + 16 * t, y: -190, width: 76 - 38 * t, height: 180), transform: nil), tint.mixed(with: deep, 0.6).darkened(by: 0.05))
            }
        }
        for side in [CGFloat(-1), 1] {
            let ear = head.ear(side, base: CGPoint(x: 45, y: -26))
            for (t, amount) in [(1, 0), (0.86, 0.3), (0.72, 0.5)] as [(CGFloat, CGFloat)] {
                canvas.add(Self.ear, deep.mixed(with: pale, amount), CGAffineTransform(translationX: 0, y: 4 * (1 - t)).scaledBy(x: t, y: t).concatenating(ear))
            }
            canvas.add(Self.ear, pale.mixed(with: blush, 0.6), CGAffineTransform(translationX: 1, y: -2).scaledBy(x: 0.5, y: 0.52).concatenating(ear))
        }
        eachLevel(of: 40) { t, tint in
            canvas.add(Self.head, tint, CGAffineTransform(translationX: -13 * t, y: -14 * t).scaledBy(x: 1 - 0.6 * t, y: 1 - 0.66 * t))
        }
        canvas.add(.ellipse(-30, -29, 11, 4.2), Tint(0xFFFFFF), CGAffineTransform(translationX: -30, y: -29).rotated(by: -0.42).translatedBy(x: 30, y: 29))

        for side in [CGFloat(-1), 1] {
            for (t, amount) in [(1, 0.22), (0.84, 0.36), (0.68, 0.48), (0.5, 0.56)] as [(CGFloat, CGFloat)] {
                canvas.add(.ellipse(48 * side, 27, 13.5 * t, 8.5 * t), pale.mixed(with: deep, 0.3).mixed(with: blush, amount))
            }
            let x = 29 * side
            if head.isShut {
                let bend: CGFloat = head.isContent ? -9 : 8, y: CGFloat = head.isContent ? 17 : 12
                canvas.add(CGPath.curve(CGPoint(x: x - 7.5, y: y), CGPoint(x: x, y: y + bend), CGPoint(x: x + 7.5, y: y)).stroked(3.6), ink)
            } else {
                let size = 0.86 + 0.14 * head.face.pupil, open = head.open
                let at = CGPoint(x: x + 7 * head.gaze.x, y: 13 + 6 * head.gaze.y)
                if open < 0.7 {
                    canvas.add(CGPath.ellipse(x + 2.5 * head.gaze.x, 11.5, 5.4, 6.4).lowered(side, x: x, y: 11), ink)
                    canvas.add(CGPath.line(CGPoint(x: x - 8, y: 11 + 1.3 * side), CGPoint(x: x + 8, y: 11 - 1.3 * side)).stroked(3.4), ink)
                    continue
                }
                canvas.add(.ellipse(at.x, at.y, 6.6 * size, 7.8 * size * open), ink)
                if open > 0.4 { canvas.add(.ellipse(at.x - 2, at.y - 3 * open, 2.2, 2.2), Tint(0xFFFFFF)) }
            }
        }
        if let gape = head.gape {
            let mouth = CGPath.ellipse(0, 21 + 9 * gape, 3 + 7 * gape, 2 + 10 * gape)
            canvas.add(mouth, ink)
            canvas.add(CGPath.ellipse(0, 23 + 18 * gape, 2 + 6 * gape, 1 + 8 * gape).intersection(mouth), blush)
        } else {
            if head.showsTongue { canvas.add(.ellipse(0, 25, 3.6, 5), blush) }
            for side in [CGFloat(-1), 1] {
                canvas.add(CGPath.curve(CGPoint(x: 0, y: 19), CGPoint(x: 3 * side, y: 25.5), CGPoint(x: 7 * side, y: 20)).stroked(2.8), ink)
            }
        }
    }

    func drawTail(_ tail: TailLine, on canvas: inout Canvas) {
        let tail = TailLine(spine: tail.spine, plumpness: 1.12)
        eachLevel { t, tint in
            let left = -1 + 0.45 * t, right = 1 - 0.95 * t
            for path in tail.bands(0, 1, left, right) + [tail.tip(left, right)] { canvas.add(path, tint) }
        }
    }
}
