import CoreGraphics

/// Draws the head in its own upright frame: the origin at its centre, y down.
enum FaceArtist {
    /// Half the width of the widest part that could show beside a hiding place.
    static let halfWidth: CGFloat = 76

    static func shapes(for pose: FacePose, isContent: Bool, showsTongue: Bool, yawn: CGFloat = 0, hangs: Bool, coat: Coat,
                       costume: Costume?, transform: CGAffineTransform) -> [PawShape] {
        let palette = coat.palette, fur = palette.fur
        // A dark mitten goes with a dark nose and ears; a white one with a white muzzle.
        let mask = palette.mitten.flatMap { $0.isDark ? $0 : nil }
        let muzzle = palette.mitten.flatMap { $0.isDark ? nil : $0 }
        let line = fur.isDark ? Tint(0x17161C) : fur.darkened(by: 0.68).mixed(with: Tint(0x3A2430), 0.5)
        let snout = muzzle ?? mask ?? fur.lightened(by: fur.isDark ? 0.1 : 0.42)
        let mouth = snout.isDark ? snout.lightened(by: 0.55) : snout.darkened(by: 0.6).mixed(with: Tint(0x5A2E3A), 0.4)

        var shapes: [PawShape] = []
        func add(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity) {
            var full = local.concatenating(transform)
            if let path = path.copy(using: &full) { shapes.append(PawShape(path: path, tint: tint)) }
        }

        // In its own shadow, or the head would melt into it.
        if hangs { add(neck, fur.darkened(by: fur.isDark ? 0.3 : 0.16)) }
        for side in [CGFloat(-1), 1] {
            let ear = earTransform(side, pose.ears)
            add(earShape, mask ?? palette.patches.map { side < 0 ? $0.dark : $0.warm } ?? fur, ear)
            add(innerEar, palette.innerEar, ear)
        }
        add(head, fur)
        if let patches = palette.patches {
            add(warmPatch, patches.warm)
            add(darkPatch, patches.dark)
        }
        if let stripe = palette.stripe.map({ fur.mixed(with: $0, 0.8) }) {
            add(streak(length: 25, width: 7.5), stripe, .init(translationX: 0, y: -42))
            for side in [CGFloat(-1), 1] {
                add(streak(length: 17, width: 7), stripe, CGAffineTransform(translationX: 15 * side, y: -44).rotated(by: 0.14 * side))
                for (y, turn) in [(8, 1.45), (20, 1.7)] as [(CGFloat, CGFloat)] {
                    add(streak(length: 15, width: 5.5), stripe, CGAffineTransform(translationX: 66 * side, y: y).rotated(by: turn * side))
                }
            }
        }
        if let muzzle {
            add(blaze, muzzle)
        } else if let mask {
            add(smudge, mask)
        } else {
            add(puffs, snout)
        }

        let blush = fur.mixed(with: pink, fur.isDark ? 0.42 : 0.55)
        for side in [CGFloat(-1), 1] { add(ellipse(53 * side, 32, 11, 6.5), blush) }

        for side in [CGFloat(-1), 1] {
            eye(side, pose, isContent: isContent, iris: palette.eyes, line: line, lid: fur.isDark ? fur.lightened(by: 0.6) : line, add)
        }

        if yawn > 0.04 {
            // The jaw drops below the head, and everything in it shows.
            let drop = min(yawn, 1.1)
            add(ellipse(0, 34 + 13 * drop, 27, 18 + 5 * drop), snout)
            let gape = ellipse(0, 31 + 13 * drop, 6 + 10 * drop, 2 + 14 * drop)
            add(gape, Tint(0x8A3A50))
            add(ellipse(0, 33 + 25 * drop, 4 + 9 * drop, 1 + 13 * drop).intersection(gape), pink)
            for side in [CGFloat(-1), 1] where drop > 0.35 {
                let top = 31 - drop * 0.6, x = 6.5 * drop * side
                let fang = rounded([CGPoint(x: x - 2.6, y: top - 1), CGPoint(x: x + 2.6, y: top - 1), CGPoint(x: x, y: top + 7 * drop)],
                                   radius: 0.8)
                add(fang.intersection(gape), Tint(0xFFFFFF))
            }
        } else {
            if showsTongue { add(tongue, pink) }
            add(stroke(smile, 2.5), mouth)
        }
        add(nose, palette.nose)
        // Mid grey on dark coats: it has to show on a white window too.
        let whisker = fur.isDark ? Tint(0xA9A3AC) : fur.darkened(by: 0.3)
        for side in [CGFloat(-1), 1] {
            for (y, end) in [(25, 21), (33, 34)] as [(CGFloat, CGFloat)] {
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 66 * side, y: y))
                path.addQuadCurve(to: CGPoint(x: 86 * side, y: end), control: CGPoint(x: 78 * side, y: y - 2))
                add(stroke(path, 1.8), whisker)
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

    private static func eye(_ side: CGFloat, _ pose: FacePose, isContent: Bool, iris: Tint, line: Tint, lid lidTint: Tint,
                            _ add: (CGPath, Tint, CGAffineTransform) -> Void) {
        let place = CGAffineTransform(translationX: 34 * side, y: 7)
        let open = min(max(pose.open, 0), 1.3)
        guard open > 0.14 else {
            let lid = CGMutablePath(), y: CGFloat = isContent ? 5 : 1
            lid.move(to: CGPoint(x: -14, y: y))
            lid.addQuadCurve(to: CGPoint(x: 14, y: y), control: CGPoint(x: 0, y: isContent ? -14 : 13))
            return add(stroke(lid, 4), lidTint, place)
        }
        let height = 19.5 * open, width: CGFloat = 18
        // Heavier above than below, like lashes.
        add(ellipse(0, -1.3, width + 1.6, height + 1.6), line, place)
        let eyeball = ellipse(0, 0, width, height)
        add(eyeball, iris, place)
        add(ellipse(0, height * 0.75, width * 0.8, height * 0.5).intersection(eyeball), iris.lightened(by: 0.4), place)
        // The pupil stays inside the iris however far it looks. Looking ahead, it
        // sits a little high, so the light along the bottom shows.
        let w = min(15 * pose.pupil, width - 1.5), h = min(16.2 * pose.pupil, 18) * open
        let gaze = min(max(pose.gaze.y, -1), 1)
        let x = min(max(pose.gaze.x, -1), 1) * (width - w), y = (gaze - 0.35 * (1 - abs(gaze))) * max(height - h, 0)
        add(ellipse(x, y, w, h), Tint(0x26202B), place)
        let shine = 5.6 * min(open, 1)
        add(ellipse(x - w * 0.34, y - h * 0.4, shine, shine), Tint(0xFFFFFF), place)
        if open > 0.6 { add(ellipse(x + w * 0.38, y + h * 0.4, 2.8, 2.8), Tint(0xFFFFFF), place) }
    }

    static func heart(_ transform: CGAffineTransform) -> PawShape? {
        var full = transform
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
        return PawShape(path: shape.copy(using: &full) ?? shape, tint: pink)
    }

    // MARK: Parts

    /// Tongues and blushes.
    private static let pink = Tint(0xF58FA3)

    private static func earTransform(_ side: CGFloat, _ ears: Double) -> CGAffineTransform {
        // Turns about its base; the left ear is the right one mirrored.
        CGAffineTransform(scaleX: side, y: 1).translatedBy(x: 45, y: -28).rotated(by: (1 - ears) * 0.3)
    }

    /// Relative to the base of the right ear.
    private static let earShape = rounded([CGPoint(x: -42, y: 6), CGPoint(x: 15, y: -66), CGPoint(x: 23, y: 26)], radius: 12)
    private static let innerEar = rounded([CGPoint(x: -25, y: 2), CGPoint(x: 11, y: -47), CGPoint(x: 16, y: 13)], radius: 8)

    private static let head: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -59))
        path.addCurve(to: CGPoint(x: 74, y: 14), control1: CGPoint(x: 47, y: -59), control2: CGPoint(x: 74, y: -24))
        path.addCurve(to: CGPoint(x: 0, y: 57), control1: CGPoint(x: 74, y: 43), control2: CGPoint(x: 47, y: 57))
        path.addCurve(to: CGPoint(x: -74, y: 14), control1: CGPoint(x: -47, y: 57), control2: CGPoint(x: -74, y: 43))
        path.addCurve(to: CGPoint(x: 0, y: -59), control1: CGPoint(x: -74, y: -24), control2: CGPoint(x: -47, y: -59))
        path.closeSubpath()
        return path
    }()

    /// What connects a head that hangs down to the cat above it.
    private static let neck = CGPath(roundedRect: CGRect(x: -40, y: -190, width: 80, height: 180), cornerWidth: 26,
                                     cornerHeight: 26, transform: nil)

    private static let warmPatch = ellipse(50, -22, 42, 40).intersection(head)
    private static let darkPatch = ellipse(-52, -40, 38, 28).intersection(head)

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
        path.move(to: CGPoint(x: 0, y: -38))
        path.addCurve(to: CGPoint(x: 38, y: 38), control1: CGPoint(x: 6, y: 12), control2: CGPoint(x: 38, y: 10))
        path.addCurve(to: CGPoint(x: 0, y: 62), control1: CGPoint(x: 38, y: 54), control2: CGPoint(x: 18, y: 62))
        path.addCurve(to: CGPoint(x: -38, y: 38), control1: CGPoint(x: -18, y: 62), control2: CGPoint(x: -38, y: 54))
        path.addCurve(to: CGPoint(x: 0, y: -38), control1: CGPoint(x: -38, y: 10), control2: CGPoint(x: -6, y: 12))
        path.closeSubpath()
        return path.intersection(head)
    }()

    /// A Siamese's dark nose.
    private static let smudge = ellipse(0, 29, 27, 19).union(ellipse(0, 16, 14, 19))

    /// Pale and soft, on either side of the mouth.
    private static let puffs = ellipse(-10, 32, 16, 12).union(ellipse(10, 32, 16, 12))

    private static let nose = rounded([CGPoint(x: -8, y: 17), CGPoint(x: 8, y: 17), CGPoint(x: 0, y: 25.5)], radius: 3.2)

    private static let smile: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -10, y: 28.5))
        path.addQuadCurve(to: CGPoint(x: 0, y: 27.5), control: CGPoint(x: -5, y: 36.5))
        path.addQuadCurve(to: CGPoint(x: 10, y: 28.5), control: CGPoint(x: 5, y: 36.5))
        return path
    }()

    private static let tongue = CGPath(roundedRect: CGRect(x: -5, y: 28, width: 10, height: 13.5), cornerWidth: 5,
                                       cornerHeight: 5, transform: nil)

    private static func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil)
    }

    /// A tabby marking: round at the top, tapering downward.
    private static func streak(length: CGFloat, width: CGFloat) -> CGPath {
        let path = CGMutablePath(), r = width / 2, top = -length / 2 + r
        path.move(to: CGPoint(x: -r, y: top))
        path.addArc(center: CGPoint(x: 0, y: top), radius: r, startAngle: .pi, endAngle: 0, clockwise: false)
        path.addQuadCurve(to: CGPoint(x: 0, y: length / 2), control: CGPoint(x: r, y: length * 0.2))
        path.addQuadCurve(to: CGPoint(x: -r, y: top), control: CGPoint(x: -r, y: length * 0.2))
        path.closeSubpath()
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
            let head = HeadPose(face: pose, isContent: beat.isContent, showsTongue: beat.showsTongue, yawn: yawn, hangs: edge == .top)
            // A head with more chin leaves the more quickly.
            let shy = Self.depth(.shy, edge), leaving = max(shy - pose.depth, 0) / (shy - Self.depth(.hidden, edge))
            let tucked = CGAffineTransform(translationX: 0, y: edge == .top ? -(look.design?.tuck ?? 0) * leaving : 0)
            drawings.append(Drawing(shapes: look.design?.face(for: head, costume: look.costume,
                                                              transform: headTransform.concatenating(tucked).concatenating(transform))
                                        ?? FaceArtist.shapes(for: pose, isContent: beat.isContent, showsTongue: beat.showsTongue, yawn: yawn,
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
            let size = 0.85 + 0.3 * min(heart.age, 1)
            let place = upright.translatedBy(x: heart.offset.x, y: heart.offset.y).scaledBy(x: size, y: size).concatenating(transform)
            drawings.append(Drawing(shapes: look.things.heart(place), lift: nil, opacity: heart.opacity))
        }
        return drawings
    }
}
