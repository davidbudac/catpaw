import CoreGraphics

/// Draws the head in its own upright frame: the origin at its centre, y down.
enum FaceArtist {
    /// Half the width of the widest part that could show beside a hiding place.
    static let halfWidth: CGFloat = 76

    static func shapes(for pose: FacePose, isContent: Bool, showsTongue: Bool, yawn: CGFloat = 0, hangs: Bool, coat: Coat,
                       costume: Costume?, transform: CGAffineTransform) -> [PawShape] {
        let palette = coat.palette
        // A dark mitten goes with a dark mask and ears; a white one with a white muzzle.
        let mask = palette.mitten.flatMap { $0.isDark ? $0 : nil }
        let muzzle = palette.mitten.flatMap { $0.isDark ? nil : $0 }
        let base = mask ?? palette.fur
        let line = base.isDark ? base.lightened(by: 0.5) : base.darkened(by: 0.62)
        let snout = muzzle ?? base
        let mouth = snout.isDark ? snout.lightened(by: 0.5) : snout.darkened(by: 0.62)

        var shapes: [PawShape] = []
        func add(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity) {
            var full = local.concatenating(transform)
            if let path = path.copy(using: &full) { shapes.append(PawShape(path: path, tint: tint)) }
        }

        // In its own shadow, or the head would melt into it.
        if hangs { add(neck, palette.fur.darkened(by: palette.fur.isDark ? 0.3 : 0.16)) }
        for side in [CGFloat(-1), 1] {
            let ear = earTransform(side, pose.ears)
            add(earShape, mask ?? palette.patches.map { side < 0 ? $0.dark : $0.warm } ?? palette.fur, ear)
            add(innerEar, palette.beans, ear)
        }
        add(head, palette.fur)
        if let patches = palette.patches {
            add(warmPatch, patches.warm)
            add(darkPatch, patches.dark)
        }
        if let mask { add(ellipse(0, 14, 50, 37), mask) }
        if let stripe = palette.stripe {
            add(streak(length: 24, width: 8), stripe, .init(translationX: 0, y: -41))
            for side in [CGFloat(-1), 1] {
                add(streak(length: 17, width: 7), stripe, CGAffineTransform(translationX: 17 * side, y: -41).rotated(by: 0.16 * side))
                for (y, turn) in [(6, 1.45), (19, 1.75)] as [(CGFloat, CGFloat)] {
                    add(streak(length: 16, width: 6), stripe, CGAffineTransform(translationX: 61 * side, y: y).rotated(by: turn * side))
                }
            }
        }
        if let muzzle { add(blaze, muzzle) }

        let blush = (muzzle ?? base).mixed(with: palette.beans, base.isDark ? 0.3 : 0.55)
        for side in [CGFloat(-1), 1] where mask == nil { add(ellipse(47 * side, 27, 9, 5.5), palette.fur.mixed(with: blush, 0.8)) }

        for side in [CGFloat(-1), 1] { eye(side, pose, isContent: isContent, iris: palette.eyes, line: line, add) }

        if yawn > 0.04 {
            // The jaw drops below the head, and everything in it shows.
            let drop = min(yawn, 1.1)
            add(ellipse(0, 34 + 13 * drop, 27, 18 + 5 * drop), snout)
            let gape = ellipse(0, 31 + 14 * drop, 6 + 11 * drop, 2 + 15 * drop)
            add(gape, Tint(0x7A2F45))
            add(ellipse(0, 33 + 26 * drop, 4 + 8 * drop, 1 + 13 * drop).intersection(gape), Tint(0xF2788F))
            for side in [CGFloat(-1), 1] where drop > 0.35 {
                let top = 31 - drop * 0.6, x = 7.5 * drop * side
                let fang = CGMutablePath()
                fang.addLines(between: [CGPoint(x: x - 3, y: top), CGPoint(x: x + 3, y: top), CGPoint(x: x, y: top + 9 * drop)])
                fang.closeSubpath()
                add(fang.intersection(gape), Tint(0xFFFFFF))
            }
        } else {
            if showsTongue { add(tongue, Tint(0xF2788F)) }
            add(stroke(smile, 2.6), mouth)
        }
        add(nose, palette.beans.darkened(by: 0.12))
        let whisker = base.isDark ? Tint(0xD9D4D8) : palette.fur.darkened(by: 0.38)
        for side in [CGFloat(-1), 1] {
            for (y, end) in [(21, 13), (27, 27), (33, 40)] as [(CGFloat, CGFloat)] {
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 56 * side, y: y))
                path.addQuadCurve(to: CGPoint(x: 94 * side, y: end), control: CGPoint(x: 76 * side, y: y - 2))
                add(stroke(path, 1.7), whisker)
            }
        }
        switch costume {
        case .santa:
            add(santaHat, Tint(0xD93A3F))
            add(stroke(hatBand, 17), Tint(0xFBF8F3))
            add(ellipse(47, -84, 10.5, 10.5), Tint(0xFBF8F3))
        case .witch:
            add(witchHat, Tint(0x4B3A63))
            add(stroke(hatBand, 11), Tint(0xF08A2E))
            add(ellipse(0, -47, 62, 7.5), Tint(0x3C2E50))
        case .party:
            add(partyHat, Tint(0x4FA3D9))
            for (y, half) in [(-62, 18), (-82, 10)] as [(CGFloat, CGFloat)] {
                let band = CGMutablePath()
                band.move(to: CGPoint(x: -half, y: y + 3))
                band.addLine(to: CGPoint(x: half, y: y - 3))
                add(band.copy(strokingWithWidth: 6, lineCap: .butt, lineJoin: .round, miterLimit: 1), Tint(0xFFD95A))
            }
            add(ellipse(0, -104, 8, 8), Tint(0xF2667F))
        case nil:
            break
        }
        return shapes
    }

    private static func eye(_ side: CGFloat, _ pose: FacePose, isContent: Bool, iris: Tint, line: Tint,
                            _ add: (CGPath, Tint, CGAffineTransform) -> Void) {
        let place = CGAffineTransform(translationX: 31 * side, y: 5)
        let open = min(max(pose.open, 0), 1.3)
        guard open > 0.14 else {
            let lid = CGMutablePath()
            lid.move(to: CGPoint(x: -13, y: isContent ? 5 : 0))
            lid.addQuadCurve(to: CGPoint(x: 13, y: isContent ? 5 : 0), control: CGPoint(x: 0, y: isContent ? -13 : 10))
            return add(stroke(lid, 3.8), line, place)
        }
        let height = 17.5 * open, width: CGFloat = 15.5
        add(ellipse(0, 0, width + 2, height + 2), line, place)
        add(ellipse(0, 0, width, height), iris, place)
        // The pupil stays inside the iris however far it looks.
        let w = min(10.5 * pose.pupil, 13), h = min(13.5 * pose.pupil, 16) * open
        let x = min(max(pose.gaze.x, -1), 1) * (width - w), y = min(max(pose.gaze.y, -1), 1) * max(height - h, 0)
        add(ellipse(x, y, w, h), Tint(0x26222B), place)
        let shine = min(open, 1)
        add(ellipse(x - 3.4, y - h * 0.42, 3.9 * shine, 3.9 * shine), Tint(0xFFFFFF), place)
        if open > 0.6 { add(ellipse(x + 3.6, y + h * 0.4, 1.9, 1.9), Tint(0xFFFFFF), place) }
    }

    static func heart(at point: CGPoint, size: CGFloat, transform: CGAffineTransform) -> PawShape? {
        var full = CGAffineTransform(translationX: point.x, y: point.y).scaledBy(x: size, y: size).concatenating(transform)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 9))
        path.addCurve(to: CGPoint(x: 0, y: -5), control1: CGPoint(x: -17, y: -3), control2: CGPoint(x: -8, y: -15))
        path.addCurve(to: CGPoint(x: 0, y: 9), control1: CGPoint(x: 8, y: -15), control2: CGPoint(x: 17, y: -3))
        return path.copy(using: &full).map { PawShape(path: $0, tint: Tint(0xF2667F)) }
    }

    /// A tongue at work on something beside the mouth.
    static func tongue(toward side: Double, reach: Double, transform: CGAffineTransform) -> PawShape {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 1 * side, y: 35))
        path.addQuadCurve(to: CGPoint(x: (10 + 13 * reach) * side, y: 41 - 12 * reach), control: CGPoint(x: 9 * side, y: 42))
        var full = transform
        let shape = stroke(path, 10)
        return PawShape(path: shape.copy(using: &full) ?? shape, tint: Tint(0xF2788F))
    }

    // MARK: Parts

    private static func earTransform(_ side: CGFloat, _ ears: Double) -> CGAffineTransform {
        // Turns about its base; the left ear is the right one mirrored.
        CGAffineTransform(scaleX: side, y: 1).translatedBy(x: 44, y: -30).rotated(by: (1 - ears) * 0.3)
    }

    /// Relative to the base of the right ear.
    private static let earShape = rounded([CGPoint(x: -30, y: 2), CGPoint(x: 10, y: -72), CGPoint(x: 25, y: 14)], radius: 9)
    private static let innerEar = rounded([CGPoint(x: -14, y: -6), CGPoint(x: 8, y: -54), CGPoint(x: 17, y: 2)], radius: 6)

    private static let head: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -55))
        path.addCurve(to: CGPoint(x: 74, y: 8), control1: CGPoint(x: 46, y: -55), control2: CGPoint(x: 74, y: -32))
        path.addCurve(to: CGPoint(x: 0, y: 54), control1: CGPoint(x: 74, y: 40), control2: CGPoint(x: 42, y: 54))
        path.addCurve(to: CGPoint(x: -74, y: 8), control1: CGPoint(x: -42, y: 54), control2: CGPoint(x: -74, y: 40))
        path.addCurve(to: CGPoint(x: 0, y: -55), control1: CGPoint(x: -74, y: -32), control2: CGPoint(x: -46, y: -55))
        path.closeSubpath()
        return path
    }()

    /// What connects a head that hangs down to the cat above it.
    private static let neck = CGPath(roundedRect: CGRect(x: -40, y: -190, width: 80, height: 180), cornerWidth: 26,
                                     cornerHeight: 26, transform: nil)

    private static let warmPatch = ellipse(44, -16, 42, 36).intersection(head)
    private static let darkPatch = ellipse(-54, -36, 34, 24).intersection(head)

    private static let hatBand: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -33, y: -50))
        path.addQuadCurve(to: CGPoint(x: 33, y: -50), control: CGPoint(x: 0, y: -58))
        return path
    }()

    /// Flops over to one side.
    private static let santaHat: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -34, y: -50))
        path.addCurve(to: CGPoint(x: 12, y: -108), control1: CGPoint(x: -30, y: -84), control2: CGPoint(x: -12, y: -108))
        path.addCurve(to: CGPoint(x: 52, y: -84), control1: CGPoint(x: 34, y: -108), control2: CGPoint(x: 50, y: -98))
        path.addCurve(to: CGPoint(x: 34, y: -50), control1: CGPoint(x: 38, y: -88), control2: CGPoint(x: 32, y: -72))
        path.closeSubpath()
        return path
    }()

    private static let witchHat = rounded([CGPoint(x: -36, y: -46), CGPoint(x: 14, y: -128), CGPoint(x: 36, y: -46)], radius: 5)
    private static let partyHat = rounded([CGPoint(x: -26, y: -48), CGPoint(x: 0, y: -110), CGPoint(x: 26, y: -48)], radius: 4)

    /// White around the mouth, running up between the eyes.
    private static let blaze: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -40))
        path.addCurve(to: CGPoint(x: 36, y: 34), control1: CGPoint(x: 5, y: 4), control2: CGPoint(x: 36, y: 8))
        path.addCurve(to: CGPoint(x: 0, y: 54), control1: CGPoint(x: 36, y: 48), control2: CGPoint(x: 18, y: 54))
        path.addCurve(to: CGPoint(x: -36, y: 34), control1: CGPoint(x: -18, y: 54), control2: CGPoint(x: -36, y: 48))
        path.addCurve(to: CGPoint(x: 0, y: -40), control1: CGPoint(x: -36, y: 8), control2: CGPoint(x: -5, y: 4))
        path.closeSubpath()
        return path
    }()

    private static let nose = rounded([CGPoint(x: -8.5, y: 16), CGPoint(x: 8.5, y: 16), CGPoint(x: 0, y: 26)], radius: 3)

    private static let smile: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -13, y: 30))
        path.addQuadCurve(to: CGPoint(x: 0, y: 28), control: CGPoint(x: -6, y: 39))
        path.addQuadCurve(to: CGPoint(x: 13, y: 30), control: CGPoint(x: 6, y: 39))
        return path
    }()

    private static let tongue = CGPath(roundedRect: CGRect(x: -5.5, y: 29, width: 11, height: 15), cornerWidth: 5.4,
                                       cornerHeight: 5.4, transform: nil)

    private static func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil)
    }

    /// A tabby marking: a slim lens.
    private static func streak(length: CGFloat, width: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -length / 2))
        path.addQuadCurve(to: CGPoint(x: 0, y: length / 2), control: CGPoint(x: width, y: 0))
        path.addQuadCurve(to: CGPoint(x: 0, y: -length / 2), control: CGPoint(x: -width, y: 0))
        return path
    }

    private static func stroke(_ path: CGPath, _ width: CGFloat) -> CGPath {
        path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1)
    }

    private static func rounded(_ corners: [CGPoint], radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let last = corners[corners.count - 1]
        path.move(to: CGPoint(x: (last.x + corners[0].x) / 2, y: (last.y + corners[0].y) / 2))
        for (i, corner) in corners.enumerated() {
            path.addArc(tangent1End: corner, tangent2End: corners[(i + 1) % corners.count], radius: radius)
        }
        path.closeSubpath()
        return path
    }
}

extension FacePlayer {
    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        var drawings: [Drawing] = []
        if !hasLeft {
            drawings.append(Drawing(shapes: FaceArtist.shapes(for: pose, isContent: beat.isContent, showsTongue: beat.showsTongue, yawn: yawn,
                                                              hangs: edge == .top, coat: look.coat, costume: look.costume,
                                                              transform: headTransform.concatenating(transform)),
                                    lift: 0.5))
        }
        if let sneeze, sneeze < 0.55 {
            // Nobody covers their mouth.
            let s = sneeze / 0.55, nose = headTransform.concatenating(transform)
            let drops = (0..<7).compactMap { i -> PawShape? in
                // From below there is only room on either side.
                let fan = Double(i) - 3, angle = edge == .bottom ? 1.55 * (fan < 0 ? -1 : 1) + fan * 0.12 : fan * 0.3, far = (edge == .bottom ? 62 : 18) + (46 + Double(i * 5 % 4) * 9) * (1 - pow(1 - s, 2))
                let size = 2.4 + Double(i * 3 % 4) * 0.7
                var place = CGAffineTransform(translationX: sin(angle) * far, y: 24 + cos(angle) * far).concatenating(nose)
                return CGPath(ellipseIn: CGRect(x: -size, y: -size, width: size * 2, height: size * 2), transform: nil).copy(using: &place)
                    .map { PawShape(path: $0, tint: Tint(0x9CCBE8)) }
            }
            drawings.append(Drawing(shapes: drops, lift: nil, opacity: min((1 - s) * 2, 1)))
        }
        for heart in hearts {
            // Hearts rise straight up the screen from where they were let go.
            let upright = CGAffineTransform(translationX: heart.center.x, y: heart.center.y).rotated(by: -edge.angle)
            if let shape = FaceArtist.heart(at: heart.offset, size: 0.85 + 0.3 * min(heart.age, 1),
                                            transform: upright.concatenating(transform)) {
                drawings.append(Drawing(shapes: [shape], lift: nil, opacity: heart.opacity))
            }
        }
        return drawings
    }
}
