import CoreGraphics

/// Draws the head in its own upright frame: the origin at its centre, y down.
enum FaceArtist {
    /// Half the width of the widest part that could show beside a hiding place.
    static let halfWidth: CGFloat = 81

    static func shapes(for pose: FacePose, flex: FaceFlex = FaceFlex(), showsTongue: Bool, yawn: CGFloat = 0, hangs: Bool, coat: Coat,
                       costume: Costume?, transform: CGAffineTransform) -> [PawShape] {
        if coat == .tiger { return TigerArtist.face(for: pose, flex: flex, roar: yawn, hangs: hangs, transform: transform) }
        let paint = Paints(coat), palette = paint.palette, fur = paint.fur, line = paint.line, mask = paint.mask, muzzle = paint.muzzle
        let sides = [CGFloat(-1), 1]
        var sketch = Sketch(transform: lean(flex).concatenating(transform))

        // In its own shadow, or the head would melt into it.
        if hangs {
            sketch.bend = neckBend(pose, flex)
            sketch.rim(neck, line)
            sketch.add(neck, fur.darkened(by: fur.isDark ? 0.3 : 0.13))
            sketch.add(neckShade, fur.shade)
            if let stripe = palette.stripe { for path in neckStripes { sketch.both(path, stripe.darkened(by: 0.13)) } }
        }

        // One outline around ears and head together.
        let ears = sides.map { earBend($0, at: CGPoint(x: 45, y: -28), turned: (1 - pose.ears) * 0.3, flex) }
        for ear in ears {
            sketch.bend = { ear($0).applying(sag) }
            sketch.rim(earShape, line)
        }
        sketch.bend = { skin($0, flex) }
        sketch.rim(fluffyHead, line, sag)
        let isFluffed = flex.fluff > 0.04
        if isFluffed { sketch.rim(standing(flex) { _ in true }, line, sag) }

        for (side, ear) in zip(sides, ears) {
            sketch.bend = ear
            self.ear(side, fluff: flex.fluff, paint, &sketch)
        }

        // Head and markings
        sketch.bend = { skin($0, flex) }
        if isFluffed {
            sketch.add(standing(flex) { _ in true }, fur)
            // Every lock is as dark as what it grows out of.
            if let patches = palette.patches {
                sketch.add(standing(flex) { $0.root.x > 18 && $0.root.y < 8 }, patches.warm)
                sketch.add(standing(flex) { $0.root.x < -18 && $0.root.y < -18 }, patches.dark)
            }
            sketch.add(standing(flex) { $0.root.y > 20 && (muzzle == nil || !$0.isOnChin) }, fur.shade)
            if let muzzle {
                sketch.add(standing(flex) { $0.isOnChin }, muzzle)
                sketch.add(standing(flex) { $0.isOnChin }, muzzle.shade)
            }
        }
        sketch.add(fluffyHead, fur)
        if let patches = palette.patches {
            sketch.add(warmPatch, patches.warm)
            sketch.add(darkPatch, patches.dark)
        }
        if let stripe = palette.stripe {
            // The M of a tabby, and sweeps along each cheek.
            sketch.add(crownStripe, stripe)
            for path in tabbyStripes { sketch.both(path, stripe) }
        }
        if let muzzle {
            sketch.add(blaze, muzzle)
        } else if let mask {
            sketch.add(stroke(smudge, 9), mask.faded(to: 0.35))
            sketch.add(smudge, mask)
        } else {
            sketch.add(puffs, paint.snout)
        }

        // Light and shadow
        if let muzzle {
            sketch.add(shadeBesideBlaze, fur.shade)
            sketch.add(shadeOnBlaze, muzzle.shade)
        } else {
            sketch.add(headShade, fur.shade)
        }
        // Nothing shines that isn't combed.
        sketch.add(headLight, fur.light.faded(to: fur.light.a * (1 - min(flex.fluff, 1))))
        if muzzle == nil { sketch.both(puffShade, fur.shade) }
        // Pale spots above the eyes
        if mask == nil, palette.patches == nil { sketch.both(browSpot, fur.lightened(by: fur.isDark ? 0.13 : 0.4).faded(to: 0.75), .init(translationX: 0, y: -4 * flex.smile)) }
        for path in cheekHairs { sketch.both(path, paint.tick) }
        if isFluffed { for path in crossHairs { sketch.add(path, paint.tick.faded(to: min(flex.fluff * 1.5, 1))) } }
        sketch.both(blush, paint.blush(flex.smile))

        for side in sides {
            // Goes with the skin, and narrows on the side that turns away.
            let far = flex.turn.x * side, pushed = max(flex.press * side, 0), center = skin(CGPoint(x: 34 * side, y: 7), flex)
            let place = CGAffineTransform(translationX: center.x, y: center.y - 2.5 * pushed)
                .scaledBy(x: 1 - 0.16 * max(far, 0) + 0.04 * max(-far, 0) - 0.07 * pushed, y: 1)
            eye(side, open: pose.open, gaze: pose.gaze, pupil: pose.pupil, content: flex.content, at: place, paint, &sketch)
        }
        mouth(yawn: yawn, tongue: showsTongue ? 1 : 0, flex, paint, &sketch)
        nose(flex, paint, &sketch)

        // Mid grey on dark coats: it has to show on a white window too.
        for (i, (whisker, give)) in zip(whiskers, [0.26, 0.33, 0.4]).enumerated() {
            for side in sides {
                sketch.bend = whiskerBend(side, from: whisker.root, length: 33, give: give, flex)
                let off = (side < 0 ? crooked[i].left : crooked[i].right) * flex.fluff
                sketch.add(whisker.path, paint.whisker, .init(translationX: whisker.root.x, y: whisker.root.y).rotated(by: off).translatedBy(x: -whisker.root.x, y: -whisker.root.y))
            }
        }
        sketch.bend = nil
        hat(costume, at: hatPlace(flex), &sketch)
        return sketch.shapes
    }

    // MARK: One thing at a time

    /// What a coat makes of a face.
    struct Paints {
        let palette: Coat.Palette, fur: Tint, line: Tint
        /// Lines inside the fur; dark ones would drown in dark fur.
        let inner: Tint
        let tick: Tint, whisker: Tint
        /// A dark mitten goes with a dark nose and ears; a white one with a white muzzle.
        let mask: Tint?, muzzle: Tint?
        let snout: Tint, mouth: Tint

        init(_ coat: Coat) {
            palette = coat.palette
            fur = palette.fur
            line = fur.outline
            let fur = fur
            inner = fur.isDark ? fur.lightened(by: 0.34) : line
            tick = fur.isDark ? fur.lightened(by: 0.2) : (palette.stripe.map { fur.mixed(with: $0, 0.75) } ?? fur.darkened(by: 0.13))
            whisker = fur.isDark ? Tint(0xB9B3BC) : fur.darkened(by: 0.36)
            mask = palette.mitten.flatMap { $0.isDark ? $0 : nil }
            muzzle = palette.mitten.flatMap { $0.isDark ? nil : $0 }
            snout = snoutTint(coat)
            mouth = lips(coat)
        }

        func ear(_ side: CGFloat) -> Tint { mask ?? palette.patches.map { side < 0 ? $0.dark : $0.warm } ?? fur }
        func blush(_ smile: CGFloat) -> Tint { fur.mixed(with: pink, (fur.isDark ? 0.42 : 0.55) + 0.12 * smile) }
    }

    /// Without its outline. From behind it is only fur.
    static func ear(_ side: CGFloat, isAway: Bool = false, fluff: CGFloat = 0, _ paint: Paints, _ sketch: inout Sketch) {
        let tint = paint.ear(side), fur = paint.fur
        sketch.add(earShape, tint)
        if !isAway {
            sketch.add(innerEar, paint.palette.innerEar)
            sketch.add(earHollow, Tint(0x7A2348).faded(to: fur.isDark ? 0.3 : 0.2))
        }
        sketch.add(earShade, side > 0 ? fur.shade : fur.light)
        guard !isAway else { return }
        sketch.add(earFold, tint.isDark ? tint.lightened(by: 0.25) : paint.inner)
        // Long hairs growing out of the ear.
        for path in earHairs { sketch.add(path, tint.lightened(by: tint.isDark ? 0.35 : 0.68), .init(translationX: -4, y: 7).scaledBy(x: 1 + 0.3 * fluff, y: 1 + 0.4 * fluff).translatedBy(x: 4, y: -7)) }
    }

    /// - Parameters:
    ///   - curl: how far the tip of the tongue comes up in a yawn.
    ///   - tongue: how much of it was forgotten outside.
    static func mouth(yawn: CGFloat, curl: CGFloat = 0, tongue out: CGFloat, _ flex: FaceFlex, _ paint: Paints, _ sketch: inout Sketch) {
        let mouth = paint.mouth
        if yawn > 0.04 {
            // The jaw drops below the head, and everything in it shows.
            let drop = min(yawn, 1.1), jaw = ellipse(0, 34 + 13 * drop, 27, 18 + 5 * drop)
            sketch.add(stroke(jaw, Sketch.outline * 2).subtracting(head), paint.line, sag)
            sketch.add(jaw, paint.snout)
            sketch.add(crescent(jaw, 3, 5), paint.fur.shade)
            let gape = ellipse(0, 31 + 13 * drop, 6 + 10 * drop, 2 + 14 * drop)
            sketch.rim(gape, paint.line, by: 1.2)
            sketch.add(gape, Tint(0x7A2C44))
            sketch.add(ellipse(0, 22 + 13 * drop, 12 * drop, 9 * drop).intersection(gape), Tint(0x55172E))
            sketch.add(ellipse(0, 33 + 25 * drop - 7 * curl, 4 + 9 * drop - 2 * curl, 1 + 13 * drop - 3 * curl).intersection(gape), pink)
            if curl > 0.05 { sketch.add(ellipse(0, 23 + 22 * drop - 9 * curl, 7.5 * drop, 5.5 * drop * curl).intersection(gape), pink.lightened(by: 0.22)) }
            sketch.add(pen(CGPoint(x: 0, y: 25 + 22 * drop), CGPoint(x: 0.6, y: 28 + 24 * drop), CGPoint(x: 0, y: 30 + 26 * drop), 2), tongueFold)
            for side in [CGFloat(-1), 1] where drop > 0.35 {
                let top = 31 - drop * 0.6, x = 6.5 * drop * side
                let fang = rounded([CGPoint(x: x - 2.6, y: top - 1), CGPoint(x: x + 2.6, y: top - 1), CGPoint(x: x, y: top + 7 * drop)],
                                   radius: 0.8)
                sketch.add(fang.intersection(gape), Tint(0xFFFFFF))
            }
        } else {
            let place = mouthPlace(flex)
            if out > 0.05 {
                // From behind the lips, which stay where they are.
                let grown = CGAffineTransform(translationX: 0, y: 28).scaledBy(x: 1, y: out).translatedBy(x: 0, y: -28)
                sketch.rim(tongue, tongueLine, grown, by: 1)
                sketch.add(tongue, pink, grown)
                sketch.add(pen(CGPoint(x: 0, y: 31), CGPoint(x: 0.3, y: 34), CGPoint(x: 0, y: 38), 1.6), tongueFold, grown)
            }
            // From the nose down, then up into a smile at both ends.
            sketch.add(lip, mouth, place)
            sketch.both(smile, mouth, place)
            sketch.add(chin, mouth.faded(to: 0.4), place)
        }
        // Where the whiskers grow
        if yawn < 0.3 { for (x, y) in [(15.5, 28.5), (20.5, 31), (16.5, 34)] as [(CGFloat, CGFloat)] { sketch.both(ellipse(x, y, 1.05, 1.05), mouth.faded(to: 0.65)) } }
    }

    static func nose(_ flex: FaceFlex, _ paint: Paints, _ sketch: inout Sketch) {
        let sniff = nosePlace(flex)
        sketch.rim(nose, paint.snout.isDark ? paint.snout.darkened(by: 0.5) : paint.line, sniff, by: 0.9)
        sketch.add(nose, paint.palette.nose, sniff)
        sketch.add(noseShade, Tint(0x8A2348).faded(to: 0.3 * Sketch.depth), sniff)
        sketch.add(ellipse(-2.6, 18.6, 2.7, 1.2), Tint(0xFFFFFF).faded(to: 0.75 * Sketch.depth), sniff)
    }

    static func hat(_ costume: Costume?, at place: CGAffineTransform, _ sketch: inout Sketch) {
        for shape in costume.flatMap({ hats[$0] }) ?? [] { sketch.add(shape.path, shape.tint, place) }
    }

    /// Never drawn anew: a hat only moves with the head.
    private static let hats = Dictionary(uniqueKeysWithValues: Costume.allCases.map { ($0, hat($0).finished()) })

    private static func hat(_ costume: Costume) -> [PawShape] {
        var parts: [PawShape] = []
        func add(_ path: CGPath, _ tint: Tint) { parts.append(PawShape(path: path, tint: tint)) }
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
        }
        return parts
    }

    static func eye(_ side: CGFloat, open: CGFloat, gaze: CGPoint, pupil: CGFloat, content: CGFloat, at place: CGAffineTransform, _ paint: Paints,
                    _ sketch: inout Sketch) {
        let fur = paint.fur, iris = paint.palette.eyes, line = fur.isDark ? paint.line : paint.line.darkened(by: 0.35)
        let lids = Lids(open: min(open, 1.3), content: content, side: side), open = lids.open
        let bend = sketch.bend
        sketch.bend = nil
        defer { sketch.bend = bend }
        // On dark fur, a dark line would be the end of a shut eye.
        let shut = fur.isDark ? fur.lightened(by: 0.6) : line
        guard open > 0.05 else { return sketch.add(lids.lash, shut, place) }

        let width = Lids.width, tall = lids.tall, inside = (y: CGFloat(0.6), rx: width - 1.9, ry: tall - 1.9)
        sketch.rim(lids.opening, line, place, by: 1.1)
        sketch.add(lids.opening, iris.darkened(by: 0.26), place)
        sketch.add(lids.window(0, inside.y, inside.rx, inside.ry), iris, place)
        sketch.add(lids.window(0, tall * 0.72, width * 0.8, tall * 0.55, in: inside), iris.lightened(by: 0.42), place)
        // Spokes, seen best where the iris is light.
        let spokes = CGMutablePath()
        for i in 0..<9 {
            let angle = CGFloat(i - 4) * 0.36, x = sin(angle) * width * 0.6, end = sin(angle) * width * 0.86
            let y = cos(angle) * tall * 0.6, low = min(cos(angle) * tall * 0.86, (lids.lower(end) ?? 0) - 1)
            guard low > y else { continue }
            spokes.move(to: CGPoint(x: x, y: y))
            spokes.addLine(to: CGPoint(x: end, y: low))
        }
        if !spokes.isEmpty { sketch.add(stroke(spokes, 1.1), iris.darkened(by: 0.12).faded(to: 0.6), place) }
        // The pupil slides across a round eye. Looking ahead, it sits a little
        // high, so the light along the bottom shows; behind heavy lids, lower.
        let gaze = CGPoint(x: min(max(gaze.x, -1), 1), y: min(max(gaze.y, -1), 1))
        let w = min(14.3 * pupil, width - 2) * (1 - 0.06 * abs(gaze.x)), h = min(15.4 * pupil, 17.5) * tall / 19.5
        let x = gaze.x * 5.6, y = gaze.y * 5 - 1.4 * (1 - abs(gaze.y)) + 0.7 * lids.middle
        sketch.add(lids.window(x, y, w, h, in: (0, width, tall)), Tint(0x221B28), place)
        sketch.add(lids.window(x, y + h * 0.62, w * 0.6, h * 0.24, in: inside), iris.faded(to: 0.34), place)
        sketch.add(lids.shadow, Tint(0x120A1C).faded(to: 0.24), place)
        // Light doesn't look around with the eye, or only half as much.
        // Under heavy lids there is less of it.
        let glint = 0.3 + 0.7 * smooth((open - 0.2) / 0.7)
        let shine = CGPoint(x: -w * 0.36 + gaze.x * 3.3, y: (gaze.y * 2.8 - h * 0.44) * glint + lids.middle)
        sketch.add(lids.window(shine.x, shine.y, 5.4 * glint, 6 * glint), Tint(0xFFFFFF), place)
        if open > 0.6 {
            sketch.add(lids.window(shine.x + w * 0.76, shine.y + h * 0.8, 2.7, 2.7), Tint(0xFFFFFF), place)
            sketch.add(lids.window(shine.x + w * 0.42, shine.y + h, 1.4, 1.4), Tint(0xFFFFFF).faded(to: 0.8), place)
        }
        sketch.add(lids.lash, shut.mixed(with: line, smooth(open / 0.3)), place)
    }

    static func heart(at point: CGPoint, size: CGFloat, transform: CGAffineTransform) -> PawShape? {
        var full = CGAffineTransform(translationX: point.x, y: point.y).scaledBy(x: size, y: size).concatenating(transform)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 9))
        path.addCurve(to: CGPoint(x: 0, y: -5), control1: CGPoint(x: -17, y: -3), control2: CGPoint(x: -8, y: -15))
        path.addCurve(to: CGPoint(x: 0, y: 9), control1: CGPoint(x: 8, y: -15), control2: CGPoint(x: 17, y: -3))
        return path.copy(using: &full).map { PawShape(path: $0, tint: Tint(0xF2667F)) }
    }

    /// A tongue that lies on something under the chin, at `tip`: broad, and stretched when the head goes up.
    static func tongue(to tip: CGPoint, width: CGFloat, flex: FaceFlex, coat: Coat, transform: CGAffineTransform) -> [PawShape] {
        let inside = lean(flex), start = skin(CGPoint(x: 0, y: 31), flex).applying(inside), length = tip.y - start.y
        guard length > 1 else { return [] }
        // Narrow between the lips, and flat where it lies.
        let path = CGMutablePath(), w = width / 2, top = w * 0.72, r = min(w, length)
        path.move(to: CGPoint(x: start.x - top, y: start.y))
        path.addCurve(to: CGPoint(x: tip.x - w, y: tip.y - r * 0.6), control1: CGPoint(x: start.x - top, y: start.y + length * 0.3), control2: CGPoint(x: tip.x - w, y: tip.y - r * 0.6 - length * 0.25))
        path.addCurve(to: CGPoint(x: tip.x + w, y: tip.y - r * 0.6), control1: CGPoint(x: tip.x - w, y: tip.y + r * 0.25), control2: CGPoint(x: tip.x + w, y: tip.y + r * 0.25))
        path.addCurve(to: CGPoint(x: start.x + top, y: start.y), control1: CGPoint(x: tip.x + w, y: tip.y - r * 0.6 - length * 0.25), control2: CGPoint(x: start.x + top, y: start.y + length * 0.3))
        path.closeSubpath()
        var sketch = Sketch(transform: transform)
        sketch.rim(path, tongueLine, by: 1)
        sketch.add(path, pink)
        sketch.add(pen(start, CGPoint(x: (start.x + tip.x) / 2, y: (start.y + tip.y) / 2), CGPoint(x: tip.x, y: tip.y - 4), 1.7), tongueFold)
        // It comes out from behind the lips.
        if coat != .tiger {
            sketch.bend = { skin($0, flex).applying(inside) }
            sketch.add(lip, lips(coat), mouthPlace(flex))
            sketch.both(smile, lips(coat), mouthPlace(flex))
        }
        return sketch.shapes
    }

    private static func snoutTint(_ coat: Coat) -> Tint {
        let palette = coat.palette, fur = palette.fur
        return palette.mitten ?? fur.lightened(by: fur.isDark ? 0.1 : 0.5)
    }
    private static func lips(_ coat: Coat) -> Tint {
        let snout = snoutTint(coat)
        return snout.isDark ? snout.lightened(by: 0.55) : snout.darkened(by: 0.62).mixed(with: Tint(0x5A2E3A), 0.4)
    }

    // MARK: Parts

    /// Tongues and blushes.
    static let pink = Tint(0xF58FA3)
    private static let tongueLine = Tint(0xB04A66), tongueFold = Tint(0xD9607C)

    /// An outline sits a little low, so that it is heavier underneath, as if drawn with a pen.
    static let sag = CGAffineTransform(translationX: 0.25, y: Sketch.outline * 0.3)
    static let blush = ellipse(53, 32, 11, 6.5)

    /// Relative to the base of the right ear.
    static let earShape = rounded([CGPoint(x: -42, y: 6), CGPoint(x: 14.5, y: -60), CGPoint(x: 23, y: 26)], radius: 5.5)
    private static let earShade = crescent(earShape, 6, 2)
    private static let earHollow = innerEar.subtracting(moved(innerEar, -5, 9))
    private static let earFold = pen(CGPoint(x: -22, y: -4), CGPoint(x: -8, y: -28), CGPoint(x: 9, y: -43), 1.5)
    private static let earHairs = place([(-20, 5, 0.62, 21), (-13, 6, 0.42, 28), (-5, 7, 0.22, 32), (3, 8, 0.05, 26), (10, 9, -0.1, 19)]) { tuft(length: $0, width: 9, bend: 4) }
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

    /// With two locks on each cheek and a cowlick.
    static let fluffyHead: CGPath = {
        var path = head
        for side in [CGFloat(-1), 1] {
            for (x, y, turn, length, width) in [(66, 23, 1.95, 19, 18), (58, 36, 2.25, 17, 18)] as [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] {
                var t = CGAffineTransform(scaleX: side, y: 1).translatedBy(x: x, y: y).rotated(by: turn)
                path = path.union(tuft(length: length, width: width, bend: -3).copy(using: &t)!)
            }
        }
        for (x, turn, length) in [(-6, -0.6, 14), (0, -0.05, 20), (6, 0.55, 14)] as [(CGFloat, CGFloat, CGFloat)] {
            var t = CGAffineTransform(translationX: x, y: -52).rotated(by: turn)
            path = path.union(tuft(length: length, width: 12, bend: 2).copy(using: &t)!)
        }
        return path
    }()

    static let headShade = fluffyHead.subtracting(moved(head, -4, -8)).intersection(CGPath(rect: CGRect(x: -100, y: -14, width: 200, height: 120), transform: nil))
    private static let shadeBesideBlaze = headShade.subtracting(blaze), shadeOnBlaze = headShade.intersection(blaze)
    /// A soft sheen on the brow, away from the shadow.
    static let headLight = crescent(head, -4, -6)

    /// What connects a head that hangs down to the cat above it: fat and round,
    /// widest about where the edge of the screen cuts it off.
    private static let neck = ellipse(0, -92, 64, 60).union(ellipse(0, -150, 50, 60))
    private static let neckShade = neck.subtracting(moved(neck, -22, 0))
    private static let neckStripes = [CGFloat(-86), -112, -138].map { y in
        wedge(from: CGPoint(x: 66, y: y), via: CGPoint(x: 48, y: y + 6), to: CGPoint(x: 24, y: y + 7), 9).intersection(neck)
    }

    static let crownStripe = wedge(from: CGPoint(x: 0, y: -57), via: CGPoint(x: 0.5, y: -44), to: CGPoint(x: 0, y: -25), 8.5)
    /// For the right side.
    static let tabbyStripes = [
        wedge(from: CGPoint(x: 14, y: -56.5), via: CGPoint(x: 12, y: -45), to: CGPoint(x: 15.5, y: -29), 8),
        wedge(from: CGPoint(x: 74, y: 7), via: CGPoint(x: 66, y: 5), to: CGPoint(x: 57, y: 8), 7).intersection(fluffyHead),
        wedge(from: CGPoint(x: 73, y: 22), via: CGPoint(x: 66, y: 19), to: CGPoint(x: 58, y: 20), 6.5).intersection(fluffyHead),
        wedge(from: CGPoint(x: 27, y: -53), via: CGPoint(x: 25, y: -43), to: CGPoint(x: 30, y: -31), 6.5),
        wedge(from: CGPoint(x: 72, y: -10), via: CGPoint(x: 65, y: -9), to: CGPoint(x: 58, y: -4), 6).intersection(fluffyHead),
    ]
    static let cheekHairs = place([(63, 38, 2.2, 9), (54, 43, 2.4, 9), (43, 45, 2.6, 8), (46, -27, 0.6, 8), (40, -32, 0.5, 7)]) { hair($0, 1.9) }

    /// The markings of a calico, ending in locks of fur.
    static let warmPatch = place([(13, -40, -1.9, 7), (9, -24, -1.7, 7), (13, -8, -1.9, 7), (24, 7, -2.3, 7), (38, 15, -2.8, 7)]) { tuft(length: $0, width: 14, bend: 3) }
        .reduce(ellipse(50, -22, 42, 40).intersection(head)) { $0.union($1) }
    static let darkPatch = place([(-17, -48, 1.9, 7), (-17, -34, 2.2, 7), (-27, -22, 2.6, 7), (-42, -15, 3, 7), (-57, -13, 3.3, 7)]) { tuft(length: $0, width: 14, bend: -3) }
        .reduce(ellipse(-52, -40, 38, 28).intersection(head)) { $0.union($1) }

    /// Several of the same: where, turned how far, and how long.
    private static func place(_ spots: [(x: CGFloat, y: CGFloat, turn: CGFloat, length: CGFloat)], _ make: (CGFloat) -> CGPath) -> [CGPath] {
        spots.map { spot in
            var t = CGAffineTransform(translationX: spot.x, y: spot.y).rotated(by: spot.turn)
            return make(spot.length).copy(using: &t)!
        }
    }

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
    static let blaze: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -38))
        path.addCurve(to: CGPoint(x: 38, y: 38), control1: CGPoint(x: 6, y: 12), control2: CGPoint(x: 38, y: 10))
        path.addCurve(to: CGPoint(x: 0, y: 62), control1: CGPoint(x: 38, y: 54), control2: CGPoint(x: 18, y: 62))
        path.addCurve(to: CGPoint(x: -38, y: 38), control1: CGPoint(x: -18, y: 62), control2: CGPoint(x: -38, y: 54))
        path.addCurve(to: CGPoint(x: 0, y: -38), control1: CGPoint(x: -38, y: 10), control2: CGPoint(x: -6, y: 12))
        path.closeSubpath()
        // Its edge is fur too.
        return place([(10, 0, 1.0, 8), (24, 14, 1.25, 8), (34, 28, 1.6, 8), (34, 42, 1.95, 8)]) { tuft(length: $0, width: 15, bend: 3) }.reduce(path.intersection(head)) {
            var mirror = CGAffineTransform(scaleX: -1, y: 1)
            return $0.union($1).union($1.copy(using: &mirror)!)
        }
    }()

    /// A Siamese's dark nose.
    static let smudge = ellipse(0, 29, 27, 19).union(ellipse(0, 16, 14, 19))

    /// Pale and soft, on either side of the mouth.
    static let puffs = ellipse(-10, 32, 16, 12).union(ellipse(10, 32, 16, 12))
    private static let puffShade = crescent(ellipse(10, 32, 16, 12), 1.5, 4).subtracting(ellipse(-10, 32, 16, 12))
    static let browSpot: CGPath = {
        var t = CGAffineTransform(translationX: 33, y: -19).rotated(by: -0.12)
        return ellipse(0, 0, 9, 4.6).copy(using: &t)!
    }()

    private static let nose = rounded([CGPoint(x: -9, y: 16), CGPoint(x: 9, y: 16), CGPoint(x: 0, y: 26)], radius: 3.2)
    private static let noseShade = crescent(nose, 0, 3)
    /// They end in a point.
    static let whiskers = [(22, 16, 13), (28.5, 26, 26), (35, 36, 39)].map { (y: CGFloat, up: CGFloat, end: CGFloat) in
        let root = CGPoint(x: 61, y: y)
        return (root: root, path: wedge(from: root, via: CGPoint(x: 77, y: up), to: CGPoint(x: 94, y: end), 1.9))
    }

    private static let lip = pen(CGPoint(x: 0, y: 23), CGPoint(x: 0, y: 26), CGPoint(x: 0, y: 30), 2.6, isBlunt: true)
    private static let smile = pen(CGPoint(x: 0, y: 28.5), CGPoint(x: 6, y: 37), CGPoint(x: 12.5, y: 28), 2.6, isBlunt: true)
    private static let chin = pen(CGPoint(x: -5, y: 39), CGPoint(x: 0, y: 41), CGPoint(x: 5, y: 39), 2)

    private static let tongue = CGPath(roundedRect: CGRect(x: -5, y: 28, width: 10, height: 13.5), cornerWidth: 5,
                                       cornerHeight: 5, transform: nil)

    static func ellipse(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil)
    }

    static func stroke(_ path: CGPath, _ width: CGFloat) -> CGPath {
        path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1)
    }

    static func rounded(_ corners: [CGPoint], radius: CGFloat) -> CGPath {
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
            drawings.append(Drawing(shapes: FaceArtist.shapes(for: pose, flex: flex, showsTongue: beat.showsTongue, yawn: yawn,
                                                              hangs: edge == .top, coat: look.coat, costume: look.costume,
                                                              transform: headTransform.concatenating(transform)),
                                    lift: 0.5))
        }
        if let sneeze, sneeze < 0.55 {
            // Nobody covers their mouth.
            let s = sneeze / 0.55, nose = snoutTransform.concatenating(transform)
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
        if let sneeze, hasWisps {
            // Some of it stays in the air.
            let upright = CGAffineTransform(translationX: poofCenter.x, y: poofCenter.y).rotated(by: -edge.angle).concatenating(transform)
            drawings.append(Drawing(shapes: (0..<6).flatMap { FaceArtist.wisp($0, age: sneeze, coat: look.coat, transform: upright) }, lift: nil,
                                    opacity: min((Self.wispLifetime - sneeze) / 0.7, 1)))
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
