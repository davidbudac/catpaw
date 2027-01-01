import CoreGraphics

/// Draws a tiger's head, in the same frame as `FaceArtist`. Nothing about it is
/// a kitten's: small eyes under a heavy brow, a broad nose, and teeth.
enum TigerArtist {
    /// It is this much bigger than the cat.
    static let size = 2.0

    /// An arm like a tree trunk, whatever paws the cat likes to wear.
    static let paw: PawStyle.Metrics = {
        var m = PawStyle.Metrics()
        m.palm = 45
        m.palmTop = 36
        m.cheek = 0.74
        m.toe = CGSize(width: 34, height: 33)
        m.innerDistance = 33
        m.outerDistance = 35
        m.bean = CGSize(width: 13, height: 14)
        m.padScale = 1.16
        m.claw = 13
        m.wrist = 33
        m.shoulderGain = 13
        m.palmGain = 9
        return m
    }()

    private static let ink = Tint(0x1E1719)
    private static let cream = Tint(0xF7EDDC)

    static func face(for pose: FacePose, flex: FaceFlex, roar: CGFloat, hangs: Bool, transform: CGAffineTransform) -> [PawShape] {
        let palette = Coat.tiger.palette, fur = palette.fur
        let roar = min(max(roar, 0), 1.3)
        var sketch = Sketch(transform: FaceArtist.lean(flex).concatenating(transform))
        // Drawn larger than the cat, but not with a thicker pen.
        let line = fur.outline, outline = Sketch.outline / size

        if hangs {
            sketch.bend = FaceArtist.neckBend(pose, flex)
            sketch.rim(neck, line, by: outline)
            sketch.add(neck, fur.darkened(by: 0.22))
            for stripe in neckStripes { sketch.both(stripe, ink) }
            sketch.add(neckShade, fur.shade)
        }
        // Laid back when it means it.
        for side in [CGFloat(-1), 1] {
            sketch.bend = FaceArtist.earBend(side, at: CGPoint(x: 49, y: -40 + 5 * (1 - pose.ears) / 2), turned: (1 - pose.ears) * 0.25, height: 20, flex)
            sketch.add(FaceArtist.ellipse(0, -5, 20, 19), ink)
            sketch.add(FaceArtist.ellipse(-2, -2, 12, 12), cream)
            sketch.add(earHollow, Tint(0x7A2348).faded(to: 0.22 * Sketch.depth))
        }
        sketch.bend = { FaceArtist.skin($0, flex) }
        if flex.fluff > 0.04 {
            sketch.rim(FaceArtist.standing(flex) { _ in true }, line, by: outline)
            sketch.add(FaceArtist.standing(flex) { _ in true }, fur)
            sketch.add(FaceArtist.standing(flex) { $0.root.y > 10 }, cream)
            sketch.add(FaceArtist.standing(flex) { $0.root.y > 20 }, cream.shade)
        }
        // The line is a little low, so that it is heavier underneath.
        sketch.rimBoth(ruff, cream.outline, .init(translationX: 0, y: outline * 0.5), by: outline)
        sketch.rim(head, line, by: outline)
        sketch.both(ruff, cream)
        sketch.add(ruffShade, cream.shade)
        for (x, y, turn) in [(72, 24, 2.0), (66, 38, 2.2), (54, 46, 2.5), (40, 49, 2.8)] as [(CGFloat, CGFloat, CGFloat)] {
            sketch.both(hair(9, 1.6), cream.darkened(by: 0.22), .init(translationX: x, y: y).rotated(by: turn))
        }
        sketch.add(head, fur)
        sketch.both(FaceArtist.ellipse(0, 0, 17, 9), cream, .init(translationX: 31, y: -17).rotated(by: -0.35))
        sketch.both(cheek, cream)

        sketch.add(fang(length: 24, width: 9), ink, .init(translationX: 0, y: -56))
        for (x, y, turn, length, width) in [(13, -53, -0.95, 21, 8), (12, -39, -1.15, 19, 7), (30, -47, -0.6, 21, 9),
                                            (74, -14, 1.35, 27, 9), (77, 4, 1.6, 27, 9), (73, 22, 1.85, 24, 8)] as [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] {
            // Wide at the outside, pointing in.
            sketch.both(fang(length: length, width: width), ink, .init(translationX: x, y: y).rotated(by: turn))
        }

        sketch.add(headShade, fur.shade)
        sketch.add(headLight, fur.light)

        sketch.both(eye(pose, isContent: flex.content > 0.5), ink)
        if pose.open > 0.14 {
            let height = 9.5 * min(pose.open, 1.25), window = opening(height)
            sketch.both(window, palette.eyes)
            sketch.both(FaceArtist.ellipse(28, height * 0.8, 10, height * 0.6).intersection(window), palette.eyes.lightened(by: 0.45))
            let gaze = pose.gaze
            for side in [CGFloat(-1), 1] {
                // Pinpricks, except when there is something to chase.
                let r = min(4.6 * pose.pupil, 6), x = 28 * side + min(max(gaze.x, -1), 1) * 5, y = 1 + min(max(gaze.y, -1), 1) * 2.5
                let mirror = CGMutablePath()
                mirror.addPath(window, transform: .init(scaleX: side, y: 1))
                sketch.add(FaceArtist.ellipse(x, y, r, r).intersection(mirror), ink)
                sketch.add(FaceArtist.ellipse(x - 1.6, y - 1.4, 1.5, 1.5).intersection(mirror), Tint(0xFFFFFF))
            }
            sketch.both(brow(height), ink)
        }

        let drop = 25 * roar
        let jaw = FaceArtist.ellipse(0, 43 + drop, 21 + 12 * roar, 13 + 2 * roar)
        sketch.add(FaceArtist.stroke(jaw, outline * 2).subtracting(head), cream.outline)
        sketch.add(jaw, cream)
        sketch.add(crescent(jaw, 2, 4), cream.shade)
        if roar > 0.04 {
            let gape = CGPath(roundedRect: CGRect(x: -20 - 9 * roar, y: 24, width: 40 + 18 * roar, height: 18 + drop), cornerWidth: 17, cornerHeight: min(15, 9 + drop / 2), transform: nil)
            sketch.rim(gape, ink, by: outline)
            sketch.add(gape, Tint(0x5E1524))
            sketch.add(FaceArtist.ellipse(0, 30, 16 + 8 * roar, 5 + 9 * roar).intersection(gape), Tint(0x3D0C18))
            sketch.add(FaceArtist.ellipse(0, 43 + drop, 13 + 4 * roar, 6 + 9 * roar).intersection(gape), Tint(0xD9687A))
            sketch.add(pen(CGPoint(x: 0, y: 34 + drop), CGPoint(x: 0.8, y: 39 + drop), CGPoint(x: 0, y: 44 + drop), 2), Tint(0xB44A60))
            sketch.both(fang(length: 7 + 8 * roar, width: 6.5), Tint(0xFFFDF5), .init(translationX: 13 + 3 * roar, y: 40.5 + drop).rotated(by: .pi))
        }
        sketch.both(fang(length: 15 + 7 * min(roar, 1), width: 8 + 2 * roar), Tint(0xFFFDF5), .init(translationX: 13 + 6 * roar, y: 38))
        sketch.both(FaceArtist.ellipse(15, 29 - 3 * roar, 20, 14), cream)
        sketch.both(muzzleShade, cream.shade, .init(translationX: 0, y: -3 * roar))
        // The lip curls away from the teeth.
        sketch.both(lip(roar), ink)
        for (x, y) in [(17, 25), (25, 29), (18, 32)] as [(CGFloat, CGFloat)] { sketch.both(FaceArtist.ellipse(x, y - 3 * roar, 1.5, 1.5), ink) }
        sketch.add(bridge, fur)
        sketch.add(bridgeShade, fur.shade)
        // Wrinkles when it snarls.
        if roar > 0.1 {
            for y in [-1, 6] as [CGFloat] { sketch.both(fang(length: 11, width: 3.4), fur.darkened(by: 0.45), .init(translationX: 14, y: y).rotated(by: 1.15)) }
        }
        sketch.rim(nose, ink, by: outline)
        sketch.add(nose, palette.nose)
        sketch.add(noseShade, Tint(0x3A0F1E).faded(to: 0.35 * Sketch.depth))
        sketch.add(FaceArtist.ellipse(-6, 15.4, 4.4, 1.5), Tint(0xFFFFFF).faded(to: 0.55 * Sketch.depth))
        for (y, up, end) in [(24, 14, 12), (28, 24, 25), (32, 34, 38)] as [(CGFloat, CGFloat, CGFloat)] {
            let whisker = wedge(from: CGPoint(x: 28, y: y), via: CGPoint(x: 62, y: up), to: CGPoint(x: 95, y: end), 1.7)
            for side in [CGFloat(-1), 1] {
                sketch.bend = FaceArtist.whiskerBend(side, from: CGPoint(x: 28, y: y), length: 67, give: 0.2, flex)
                sketch.add(whisker, Tint(0xB9AA9A))
            }
        }
        return sketch.shapes
    }

    // MARK: Parts, for the right side where there are two

    private static let earHollow = crescent(FaceArtist.ellipse(-2, -2, 12, 12), 0, -5)

    private static let neck = FaceArtist.ellipse(0, -88, 74, 62).union(FaceArtist.ellipse(0, -150, 58, 60))
    private static let neckShade = neck.subtracting(moved(neck, -30, 0))
    /// Cut to the neck, which is round.
    private static let neckStripes = [CGFloat(-150), -122, -94, -66].map { y in
        var place = CGAffineTransform(translationX: 76, y: y).rotated(by: 1.75)
        return fang(length: 58, width: 11).copy(using: &place)!.intersection(neck)
    }

    private static let head: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -57))
        path.addCurve(to: CGPoint(x: 72, y: -6), control1: CGPoint(x: 44, y: -60), control2: CGPoint(x: 70, y: -42))
        path.addCurve(to: CGPoint(x: 0, y: 50), control1: CGPoint(x: 74, y: 28), control2: CGPoint(x: 44, y: 50))
        path.addCurve(to: CGPoint(x: -72, y: -6), control1: CGPoint(x: -44, y: 50), control2: CGPoint(x: -74, y: 28))
        path.addCurve(to: CGPoint(x: 0, y: -57), control1: CGPoint(x: -70, y: -42), control2: CGPoint(x: -44, y: -60))
        path.closeSubpath()
        return path
    }()

    /// Jagged fur along the jaw.
    private static let ruff = FaceArtist.rounded([
        CGPoint(x: 0, y: -10), CGPoint(x: 66, y: -14), CGPoint(x: 86, y: 14), CGPoint(x: 76, y: 14), CGPoint(x: 84, y: 34), CGPoint(x: 70, y: 32),
        CGPoint(x: 70, y: 50), CGPoint(x: 54, y: 43), CGPoint(x: 46, y: 58), CGPoint(x: 30, y: 48), CGPoint(x: 0, y: 50),
    ], radius: 1.5)

    private static let ruffShade: CGPath = {
        var mirror = CGAffineTransform(scaleX: -1, y: 1)
        return crescent(ruff.union(ruff.copy(using: &mirror)!), 3, 7)
    }()
    private static let headShade = crescent(head, 4, 6)
    private static let headLight = crescent(head, -3, -4)
    private static let muzzleShade = crescent(FaceArtist.ellipse(15, 29, 20, 14), 1.5, 4).subtracting(FaceArtist.ellipse(-15, 29, 20, 14))

    private static let cheek = FaceArtist.ellipse(50, 26, 19, 13).intersection(head)

    /// Broad all the way down, with the nose at the end.
    private static let bridge = FaceArtist.rounded([
        CGPoint(x: -13, y: -24), CGPoint(x: 13, y: -24), CGPoint(x: 17, y: 19), CGPoint(x: -17, y: 19),
    ], radius: 6)
    private static let bridgeShade = wedge(from: CGPoint(x: 14.5, y: 17), via: CGPoint(x: 14, y: -2), to: CGPoint(x: 11, y: -20), 6)
    private static let noseShade = crescent(nose, 0, 4)
    private static let nose = FaceArtist.rounded([CGPoint(x: -17, y: 12), CGPoint(x: 17, y: 12), CGPoint(x: 0, y: 29)], radius: 3.5)

    private static func lip(_ roar: CGFloat) -> CGPath {
        let path = CGMutablePath(), lift = 3 * roar
        path.move(to: CGPoint(x: 0, y: 26))
        path.addLine(to: CGPoint(x: 0, y: 35 - lift))
        path.addCurve(to: CGPoint(x: 32, y: 45 - lift), control1: CGPoint(x: 8, y: 46 - lift), control2: CGPoint(x: 24, y: 38 - lift))
        return FaceArtist.stroke(path, 2.8)
    }

    /// Cut off by the brow, which comes down toward the nose.
    private static func opening(_ height: CGFloat) -> CGPath {
        let below = CGMutablePath()
        below.addLines(between: [CGPoint(x: 10, y: 0.5), CGPoint(x: 46, y: -height * 1.05), CGPoint(x: 46, y: 30), CGPoint(x: 10, y: 30)])
        below.closeSubpath()
        return FaceArtist.ellipse(28, 0, 12.5, height).intersection(below)
    }

    /// The dark around the eye, or all there is to see of one that is shut.
    private static func eye(_ pose: FacePose, isContent: Bool) -> CGPath {
        guard pose.open <= 0.14 else { return FaceArtist.ellipse(28, 0.5, 15.5, 9.5 * min(pose.open, 1.25) + 2.5) }
        let lid = CGMutablePath()
        lid.move(to: CGPoint(x: 15, y: 4))
        lid.addQuadCurve(to: CGPoint(x: 41, y: -2), control: CGPoint(x: 28, y: isContent ? -9 : 9))
        return FaceArtist.stroke(lid, 4.5)
    }

    private static func brow(_ height: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 13, y: 2))
        path.addQuadCurve(to: CGPoint(x: 45, y: -height - 2), control: CGPoint(x: 28, y: -height * 0.75))
        return FaceArtist.stroke(path, 6)
    }

    /// A tooth, or a stripe: flat at the top, pointed below.
    private static func fang(length: CGFloat, width: CGFloat) -> CGPath {
        let path = CGMutablePath(), r = width / 2
        path.move(to: CGPoint(x: -r, y: 0))
        path.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: 0, y: -r * 0.6))
        path.addQuadCurve(to: CGPoint(x: 0, y: length), control: CGPoint(x: r, y: length * 0.5))
        path.addQuadCurve(to: CGPoint(x: -r, y: 0), control: CGPoint(x: -r, y: length * 0.5))
        path.closeSubpath()
        return path
    }
}
