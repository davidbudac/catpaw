import CoreGraphics

/// Mockups of a more worked-on drawing of the same cat. An experiment: nothing
/// the app shows uses this yet. Everything is still a list of filled paths, so
/// whatever is picked can move like the cat does now.
enum Treatment: String, CaseIterable {
    case now, shaded, inked, fluffy, storybook

    var title: String {
        switch self {
        case .now: "Now"
        case .shaded: "A  Soft shade"
        case .inked: "B  Inked"
        case .fluffy: "C  Fluffy"
        case .storybook: "D  Storybook"
        }
    }

    /// How far the outline sticks out around everything.
    var contour: CGFloat { self == .inked ? 2.7 : self == .storybook ? 1.5 : 0 }
    var isShaded: Bool { self == .shaded || self == .storybook }
    var isFurry: Bool { self == .fluffy || self == .storybook }
    /// Lines inside the shape: folds, toes, a few hairs.
    var hasLines: Bool { contour > 0 }
}

/// Collects shapes, back to front.
private struct Sketch {
    var shapes: [PawShape] = []
    let transform: CGAffineTransform

    mutating func add(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity) {
        var full = local.concatenating(transform)
        if let path = path.copy(using: &full) { shapes.append(PawShape(path: path, tint: tint)) }
    }

    /// The shape and a rim around it. Drawn under the shape, only the rim shows.
    mutating func rim(_ path: CGPath, _ by: CGFloat, _ tint: Tint, _ local: CGAffineTransform = .identity) {
        add(path, tint, local)
        add(path.copy(strokingWithWidth: by * 2, lineCap: .round, lineJoin: .round, miterLimit: 1), tint, local)
    }

    /// The same on both sides; made for the right one.
    mutating func both(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity) {
        for side in [CGFloat(-1), 1] { add(path, tint, local.concatenating(CGAffineTransform(scaleX: side, y: 1))) }
    }
}

private extension Tint {
    /// Shadows are plum on anything light, and nearly black on anything dark.
    var shadow: Tint { isDark ? Tint(0x07060F).faded(to: 0.34) : Tint(0x6A2A55).faded(to: 0.15) }
}

/// The colours a treatment makes out of a coat's few.
private struct Inks {
    let fur, line, inner, shade, light, tick, glint: Tint

    init(_ coat: Coat, _ treatment: Treatment) {
        let palette = coat.palette, fur = palette.fur
        self.fur = fur
        let ink = fur.isDark ? Tint(0x131219) : Tint(0x35202B)
        // Bold lines are nearly black; fine ones are the fur's own colour, only deeper.
        line = treatment == .inked ? ink : fur.isDark ? Tint(0x15141B) : fur.darkened(by: 0.52).mixed(with: Tint(0x4A2236), 0.45)
        // Dark lines would drown in dark fur.
        inner = fur.isDark ? fur.lightened(by: 0.34) : line
        shade = fur.isDark ? Tint(0x07060F).faded(to: 0.36) : Tint(0x6A2A55).faded(to: 0.17)
        light = Tint(0xFFFFFF).faded(to: fur.isDark ? 0.09 : 0.24)
        tick = fur.isDark ? fur.lightened(by: 0.2) : (palette.stripe.map { fur.mixed(with: $0, 0.75) } ?? fur.darkened(by: 0.13))
        glint = fur.lightened(by: fur.isDark ? 0.13 : 0.4)
    }
}

enum DetailArtist {
    // MARK: Head

    static func face(_ treatment: Treatment, pose: FacePose, isContent: Bool = false, yawn: CGFloat = 0, hangs: Bool = true,
                     coat: Coat, transform: CGAffineTransform) -> [PawShape] {
        if treatment == .now {
            return FaceArtist.shapes(for: pose, isContent: isContent, showsTongue: false, yawn: yawn, hangs: hangs, coat: coat,
                                     costume: nil, transform: transform)
        }
        let palette = coat.palette, inks = Inks(coat, treatment), fur = palette.fur
        let mask = palette.mitten.flatMap { $0.isDark ? $0 : nil }, muzzle = palette.mitten.flatMap { $0.isDark ? nil : $0 }
        let snout = muzzle ?? mask ?? fur.lightened(by: fur.isDark ? 0.1 : 0.5)
        let mouth = snout.isDark ? snout.lightened(by: 0.55) : treatment == .inked ? inks.line : snout.darkened(by: 0.62).mixed(with: Tint(0x5A2E3A), 0.4)
        let isFurry = treatment.isFurry
        let skull = isFurry ? furryHead : FaceArtist.head
        let earPath = isFurry ? furryEar : FaceArtist.earShape
        var sketch = Sketch(transform: transform)

        // Neck
        if hangs {
            let tint = fur.darkened(by: fur.isDark ? 0.3 : 0.13)
            if treatment.contour > 0 { sketch.rim(FaceArtist.neck, treatment.contour, inks.line) }
            sketch.add(FaceArtist.neck, tint)
            if treatment.isShaded { sketch.add(CGPath(rect: CGRect(x: 20, y: -190, width: 20, height: 180), transform: nil), inks.shade) }
            if let stripe = palette.stripe, isFurry || treatment.isShaded {
                for y in [-86, -112, -138] as [CGFloat] { sketch.both(wedge(from: CGPoint(x: 40, y: y), via: CGPoint(x: 26, y: y + 6), to: CGPoint(x: 8, y: y + 7), 8).intersection(FaceArtist.neck), stripe.darkened(by: 0.13)) }
            }
        }

        // One outline around ears and head together. It sits a little low, so
        // that it is heavier underneath, as if drawn with a pen.
        let sides = [CGFloat(-1), 1]
        if treatment.contour > 0 {
            let sag = CGAffineTransform(translationX: 0.25, y: treatment.contour * 0.3)
            for side in sides { sketch.rim(earPath, treatment.contour, inks.line, FaceArtist.earTransform(side, pose.ears).concatenating(sag)) }
            sketch.rim(skull, treatment.contour, inks.line, sag)
        }

        // Ears
        for side in sides {
            let ear = FaceArtist.earTransform(side, pose.ears)
            let tint = mask ?? palette.patches.map { side < 0 ? $0.dark : $0.warm } ?? fur
            sketch.add(earPath, tint, ear)
            sketch.add(FaceArtist.innerEar, palette.innerEar, ear)
            if treatment.isShaded || isFurry { sketch.add(earHollow, Tint(0x7A2348).faded(to: fur.isDark ? 0.3 : 0.2), ear) }
            if treatment.isShaded { sketch.add(isFurry ? furryEarShade : earShade, side > 0 ? inks.shade : inks.light, ear) }
            if treatment.hasLines {
                sketch.add(pen(CGPoint(x: -22, y: -4), CGPoint(x: -8, y: -28), CGPoint(x: 9, y: -43), treatment == .inked ? 2.2 : 1.5), tint.isDark ? tint.lightened(by: 0.25) : inks.inner, ear)
            }
            if isFurry {
                // Long hairs growing out of the ear.
                let hair = (tint.isDark ? tint.lightened(by: 0.35) : tint.lightened(by: 0.68))
                let tufts: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(-20, 5, 21, 0.62), (-13, 6, 28, 0.42), (-5, 7, 32, 0.22), (3, 8, 26, 0.05), (10, 9, 19, -0.1)]
                for (x, y, length, turn) in tufts {
                    sketch.add(tuft(length: length, width: 9, bend: 4), hair, CGAffineTransform(translationX: x, y: y).rotated(by: turn).concatenating(ear))
                }
            }
        }

        // Head and markings
        sketch.add(skull, fur)
        if let patches = palette.patches {
            sketch.add(FaceArtist.warmPatch, patches.warm)
            sketch.add(FaceArtist.darkPatch, patches.dark)
            if isFurry {
                for (x, y, turn) in [(13, -40, -1.9), (9, -24, -1.7), (13, -8, -1.9), (24, 7, -2.3), (38, 15, -2.8)] as [(CGFloat, CGFloat, CGFloat)] {
                    sketch.add(tuft(length: 7, width: 14, bend: 3), patches.warm, .init(translationX: x, y: y).rotated(by: turn))
                }
                for (x, y, turn) in [(-17, -48, 1.9), (-17, -34, 2.2), (-27, -22, 2.6), (-42, -15, 3), (-57, -13, 3.3)] as [(CGFloat, CGFloat, CGFloat)] {
                    sketch.add(tuft(length: 7, width: 14, bend: -3), patches.dark, .init(translationX: x, y: y).rotated(by: turn))
                }
            }
        }
        if let stripe = palette.stripe.map({ fur.mixed(with: $0, isFurry ? 1 : 0.88) }) {
            // The M of a tabby, and two sweeps along each cheek.
            sketch.add(wedge(from: CGPoint(x: 0, y: -57), via: CGPoint(x: 0.5, y: -44), to: CGPoint(x: 0, y: -25), 8.5), stripe)
            sketch.both(wedge(from: CGPoint(x: 14, y: -56.5), via: CGPoint(x: 12, y: -45), to: CGPoint(x: 15.5, y: -29), 8), stripe)
            sketch.both(wedge(from: CGPoint(x: 74, y: 7), via: CGPoint(x: 66, y: 5), to: CGPoint(x: 57, y: 8), 7).intersection(skull), stripe)
            sketch.both(wedge(from: CGPoint(x: 73, y: 22), via: CGPoint(x: 66, y: 19), to: CGPoint(x: 58, y: 20), 6.5).intersection(skull), stripe)
            if treatment != .inked {
                sketch.both(wedge(from: CGPoint(x: 27, y: -53), via: CGPoint(x: 25, y: -43), to: CGPoint(x: 30, y: -31), 6.5), stripe)
                sketch.both(wedge(from: CGPoint(x: 72, y: -10), via: CGPoint(x: 65, y: -9), to: CGPoint(x: 58, y: -4), 6).intersection(skull), stripe)
            }
        }
        if let muzzle {
            sketch.add(FaceArtist.blaze, muzzle)
            if isFurry {
                for (x, y, turn) in [(13, 0, 1.0), (27, 14, 1.25), (37, 28, 1.6), (37, 42, 1.95)] as [(CGFloat, CGFloat, CGFloat)] {
                    sketch.both(tuft(length: 8, width: 15, bend: 3), muzzle, .init(translationX: x - 3, y: y).rotated(by: turn))
                }
            }
        } else if let mask {
            if isFurry || treatment.isShaded { sketch.add(FaceArtist.smudge.copy(strokingWithWidth: 9, lineCap: .round, lineJoin: .round, miterLimit: 1), mask.faded(to: 0.35)) }
            sketch.add(FaceArtist.smudge, mask)
        } else {
            sketch.add(FaceArtist.puffs, snout)
        }

        // Light and shadow
        if treatment.isShaded {
            let shadow = isFurry ? furryShade : headShade
            if let muzzle {
                sketch.add(shadow.subtracting(FaceArtist.blaze), inks.shade)
                sketch.add(shadow.intersection(FaceArtist.blaze), muzzle.shadow)
            } else {
                sketch.add(shadow, inks.shade)
            }
            sketch.add(headLight, inks.light)
            if muzzle == nil { sketch.both(puffShade, inks.shade) }
        }
        // Pale spots above the eyes
        if isFurry, mask == nil, palette.patches == nil {
            sketch.both(FaceArtist.ellipse(0, 0, 9, 4.6), inks.glint.faded(to: 0.75), .init(translationX: 33, y: -19).rotated(by: -0.12))
        }
        if isFurry {
            for (x, y, turn, length) in [(63, 38, 2.2, 9), (54, 43, 2.4, 9), (43, 45, 2.6, 8), (46, -27, 0.6, 8), (40, -32, 0.5, 7)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                sketch.both(hair(length, 1.9), inks.tick, .init(translationX: x, y: y).rotated(by: turn))
            }
        }
        if treatment == .inked {
            // Hatching where the shadow would be, and a tuft on the crown.
            for i in 0..<4 {
                let x = 34 + CGFloat(i) * 7.5
                sketch.add(pen(CGPoint(x: x, y: 50 - CGFloat(i) * 3.2), CGPoint(x: x + 3, y: 45 - CGFloat(i) * 3.4), CGPoint(x: x + 7, y: 41.5 - CGFloat(i) * 4), 1.7), inks.inner)
            }
            sketch.both(pen(CGPoint(x: 22, y: -48), CGPoint(x: 28, y: -46), CGPoint(x: 33, y: -42), 1.8), palette.stripe == nil ? inks.inner : fur)
        }

        let blush = fur.mixed(with: FaceArtist.pink, fur.isDark ? 0.42 : 0.55)
        sketch.both(FaceArtist.ellipse(53, 32, 11, 6.5), blush)
        if treatment == .inked || treatment == .storybook {
            for i in 0..<3 {
                let x = 47 + CGFloat(i) * 5.5
                sketch.both(pen(CGPoint(x: x + 2, y: 29), CGPoint(x: x + 1, y: 32), CGPoint(x: x - 1, y: 35), 1.5), blush.mixed(with: Tint(0xD9476B), 0.55))
            }
        }

        for side in sides { eye(side, treatment, pose, isContent: isContent, iris: palette.eyes, inks: inks, &sketch) }

        // Mouth
        if yawn > 0.04 {
            let drop = min(yawn, 1.1)
            let jaw = FaceArtist.ellipse(0, 34 + 13 * drop, 27, 18 + 5 * drop)
            if treatment.contour > 0 {
                sketch.add(jaw.copy(strokingWithWidth: treatment.contour * 2, lineCap: .round, lineJoin: .round, miterLimit: 1).subtracting(FaceArtist.head), inks.line, .init(translationX: 0, y: treatment.contour * 0.3))
            }
            sketch.add(jaw, snout)
            if treatment.isShaded { sketch.add(crescent(jaw, 3, 5), inks.shade) }
            let gape = FaceArtist.ellipse(0, 31 + 13 * drop, 6 + 10 * drop, 2 + 14 * drop)
            if treatment.hasLines { sketch.rim(gape, treatment == .inked ? 2.2 : 1.2, inks.line) }
            sketch.add(gape, Tint(0x7A2C44))
            sketch.add(FaceArtist.ellipse(0, 22 + 13 * drop, 12 * drop, 9 * drop).intersection(gape), Tint(0x55172E))
            let tongue = FaceArtist.ellipse(0, 33 + 25 * drop, 4 + 9 * drop, 1 + 13 * drop).intersection(gape)
            sketch.add(tongue, FaceArtist.pink)
            sketch.add(pen(CGPoint(x: 0, y: 25 + 22 * drop), CGPoint(x: 0.6, y: 28 + 24 * drop), CGPoint(x: 0, y: 30 + 26 * drop), 2), Tint(0xD9607C))
            for side in sides where drop > 0.35 {
                let top = 31 - drop * 0.6, x = 6.5 * drop * side
                let fang = FaceArtist.rounded([CGPoint(x: x - 2.6, y: top - 1), CGPoint(x: x + 2.6, y: top - 1), CGPoint(x: x, y: top + 7 * drop)], radius: 0.8)
                sketch.add(fang.intersection(gape), Tint(0xFFFFFF))
            }
        } else {
            let weight: CGFloat = treatment == .inked ? 3 : 2.6
            // From the nose down, then up into a smile at both ends.
            sketch.add(pen(CGPoint(x: 0, y: 23), CGPoint(x: 0, y: 26), CGPoint(x: 0, y: 30), weight, isBlunt: true), mouth)
            sketch.both(pen(CGPoint(x: 0, y: 28.5), CGPoint(x: 6, y: 37), CGPoint(x: 12.5, y: 28), weight, isBlunt: true), mouth)
            if treatment.isShaded || isFurry { sketch.add(pen(CGPoint(x: -5, y: 39), CGPoint(x: 0, y: 41), CGPoint(x: 5, y: 39), 2), mouth.faded(to: 0.4)) }
        }
        // Where the whiskers grow
        for (x, y) in [(14.5, 28.5), (19.5, 31), (15.5, 34)] as [(CGFloat, CGFloat)] where yawn < 0.3 {
            sketch.both(FaceArtist.ellipse(x + 1, y, 1.05, 1.05), mouth.faded(to: 0.65))
        }

        // Nose
        if treatment.hasLines { sketch.rim(nosePath, treatment == .inked ? 1.7 : 0.9, snout.isDark ? snout.darkened(by: 0.5) : inks.line) }
        sketch.add(nosePath, palette.nose)
        sketch.add(crescent(nosePath, 0, 3), Tint(0x8A2348).faded(to: 0.3))
        sketch.add(FaceArtist.ellipse(-2.6, 18.6, 2.7, 1.2), Tint(0xFFFFFF).faded(to: 0.75))

        // Longer than now, and they end in a point.
        let whisker = fur.isDark ? Tint(0xB9B3BC) : treatment == .inked ? inks.line : fur.darkened(by: 0.36)
        for (y, up, end) in [(22, 16, 13), (28.5, 26, 26), (35, 36, 39)] as [(CGFloat, CGFloat, CGFloat)] {
            sketch.both(wedge(from: CGPoint(x: 61, y: y), via: CGPoint(x: 77, y: up), to: CGPoint(x: 94, y: end), treatment == .inked ? 2.2 : 1.9), whisker)
        }
        return sketch.shapes
    }

    private static func eye(_ side: CGFloat, _ treatment: Treatment, _ pose: FacePose, isContent: Bool, iris: Tint, inks: Inks, _ sketch: inout Sketch) {
        // The outer corner is always at +x; what the light does is not mirrored.
        let place = CGAffineTransform(translationX: 34 * side, y: 7)
        let mirrored = CGAffineTransform(scaleX: side, y: 1).concatenating(place)
        let open = min(max(pose.open, 0), 1.3), line = treatment == .inked ? inks.line : inks.fur.isDark ? Tint(0x15141B) : inks.line.darkened(by: 0.35)
        guard open > 0.14 else {
            let lid = inks.fur.isDark ? inks.fur.lightened(by: 0.6) : line, y: CGFloat = isContent ? 5 : 1
            sketch.add(pen(CGPoint(x: -14.5, y: y), CGPoint(x: 0, y: isContent ? -15 : 14), CGPoint(x: 15.5, y: y - 0.5), 5, isBlunt: true), lid, mirrored)
            return
        }
        let height = 19.5 * open, width: CGFloat = 18
        sketch.add(FaceArtist.ellipse(0, -1.5, width + 2, height + 1.8), line, place)
        let ball = FaceArtist.ellipse(0, 0, width, height)
        sketch.add(ball, iris.darkened(by: 0.26), place)
        let inside = FaceArtist.ellipse(0, 0.6, width - 1.9, height - 1.9 * min(open, 1))
        sketch.add(inside, iris, place)
        sketch.add(FaceArtist.ellipse(0, height * 0.72, width * 0.8, height * 0.55).intersection(inside), iris.lightened(by: 0.42), place)

        let w = min(14.3 * pose.pupil, width - 2), h = min(15.4 * pose.pupil, 17.5) * open
        let gaze = min(max(pose.gaze.y, -1), 1)
        let x = min(max(pose.gaze.x, -1), 1) * (width - w), y = (gaze - 0.35 * (1 - abs(gaze))) * max(height - h, 0)
        if treatment != .inked {
            // Spokes, seen best where the iris is light.
            for i in 0..<9 {
                let angle = CGFloat(i - 4) * 0.36
                let spoke = CGMutablePath()
                spoke.move(to: CGPoint(x: sin(angle) * width * 0.6, y: cos(angle) * height * 0.6))
                spoke.addLine(to: CGPoint(x: sin(angle) * width * 0.86, y: cos(angle) * height * 0.86))
                sketch.add(FaceArtist.stroke(spoke, 1.1).intersection(inside), iris.darkened(by: 0.12).faded(to: 0.6), place)
            }
        }
        let pupil = FaceArtist.ellipse(x, y, w, h)
        sketch.add(pupil.intersection(ball), Tint(0x221B28), place)
        if treatment != .inked { sketch.add(FaceArtist.ellipse(x, y + h * 0.62, w * 0.6, h * 0.24), iris.faded(to: 0.34), place) }
        // The lid throws a shadow.
        sketch.add(ball.subtracting(FaceArtist.ellipse(0, height * 0.42, width * 1.25, height * 1.12)), Tint(0x120A1C).faded(to: 0.24), place)
        let shine = min(open, 1)
        sketch.add(FaceArtist.ellipse(0, 0, 5.4 * shine, 6 * shine), Tint(0xFFFFFF), CGAffineTransform(translationX: x - w * 0.36, y: y - h * 0.38).rotated(by: 0.5).concatenating(place))
        if open > 0.6 {
            sketch.add(FaceArtist.ellipse(x + w * 0.4, y + h * 0.42, 2.7, 2.7), Tint(0xFFFFFF), place)
            sketch.add(FaceArtist.ellipse(x + w * 0.06, y + h * 0.62, 1.4, 1.4), Tint(0xFFFFFF).faded(to: 0.8), place)
        }
    }

    // MARK: Paw

    static func paw(_ treatment: Treatment, pose: Pose, coat: Coat, style: PawStyle, palmDown: Bool = false, transform: CGAffineTransform) -> [PawShape] {
        if treatment == .now { return PawArtist.shapes(for: pose, coat: coat, style: style, palmDown: palmDown, transform: transform) }
        let palette = coat.palette, inks = Inks(coat, treatment), metrics = style.metrics
        let limb = Limb(pose: pose, shoulder: 0, metrics: metrics)
        let tube = Tube(root: limb.joints[0].distance, end: -30, surface: limb.surface(at:across:))
        let pawTint = palette.mitten ?? palette.fur
        // Shadows and hairs on a mitten go by its colour, not by the arm's.
        let pawInks = palette.mitten.map { mitten in
            (shade: mitten.isDark ? Tint(0x07060F).faded(to: 0.3) : Tint(0x6A2A55).faded(to: 0.13), tick: mitten.isDark ? mitten.lightened(by: 0.2) : mitten.darkened(by: 0.13),
             line: mitten.isDark ? mitten.lightened(by: 0.3) : treatment == .inked ? Tint(0x35202B) : palette.crease.darkened(by: 0.3).mixed(with: Tint(0x8A4A62), 0.35))
        } ?? (shade: inks.shade, tick: inks.tick, line: inks.inner)
        var sketch = Sketch(transform: transform)

        let place = limb.pawTransform(pose), splay = CGFloat(min(max(pose.splay, -1.2), 1.3))
        let toes = (0..<4).map { PawArtist.toe($0, splay: splay, metrics).concatenating(place) }
        let toe = FaceArtist.ellipse(0, 0, metrics.toe.width / 2, metrics.toe.height / 2)
        let palm = PawArtist.palm(metrics), arm = limb.outline(sleeveOnly: palette.mitten != nil)

        // Outline of the whole, then the whole on top: no lines at the joins.
        if treatment.contour > 0 {
            let w = treatment.contour, sag = CGAffineTransform(translationX: 0.25, y: w * 0.25)
            sketch.rim(limb.outline(sleeveOnly: false), w, inks.line, sag)
            if metrics.hasFluff { sketch.rim(PawArtist.fluff(metrics), w, inks.line, place.concatenating(sag)) }
            sketch.rim(palm, w, inks.line, place.concatenating(sag))
            for t in toes { sketch.rim(toe, w, inks.line, t.concatenating(sag)) }
            if treatment.isFurry { for fringe in tube.fringe(from: 34) { sketch.rim(fringe, w, inks.line, sag) } }
        }
        // Arm
        sketch.add(arm, inks.fur)
        if treatment.isFurry { for fringe in tube.fringe(from: 34) { sketch.add(fringe, inks.fur) } }
        if let stripe = palette.stripe {
            let first: CGFloat = palette.mitten == nil ? 14 : 34
            for path in tube.bands(from: first, every: 31, thickness: 6.2, isJagged: treatment.isFurry) { sketch.add(path, stripe) }
        }
        if let patches = palette.patches {
            for (i, path) in limb.patches().enumerated() { sketch.add(path, i.isMultiple(of: 2) ? patches.warm : patches.dark) }
        }
        if let mitten = palette.mitten {
            sketch.add(limb.mitten(), mitten)
            if treatment.isFurry {
                // The sleeve's fur falls over it.
                for (i, across) in stride(from: CGFloat(-0.88), through: 0.9, by: 0.29).enumerated() {
                    sketch.add(tube.spike(at: 23, across: across, length: i.isMultiple(of: 2) ? 15 : 10, width: 0.4), inks.fur)
                }
            }
        }
        let down = atan2(CGFloat(1), 0.7)
        if treatment.isShaded {
            if palette.mitten == nil {
                sketch.add(tube.side(1, inset: 0.42), inks.shade)
            } else {
                sketch.add(tube.side(1, inset: 0.42, from: 25), inks.shade)
                sketch.add(tube.side(1, inset: 0.42, to: 25), pawInks.shade)
            }
            sketch.add(tube.side(-1, inset: 0.2, from: 20, isTapered: true), inks.light)
        }
        if treatment.isFurry {
            for (i, d) in stride(from: CGFloat(26), to: tube.root - 10, by: 17).enumerated() where d > 40 || palette.mitten == nil {
                let across = [CGFloat(-0.3), 0.42, 0.05, -0.55, 0.25][i % 5]
                sketch.add(tube.hair(at: d, across: across, length: 9, width: 1.9), i % 3 == 2 ? inks.glint : inks.tick)
            }
        }
        if treatment == .inked {
            for (i, d) in stride(from: CGFloat(palette.mitten == nil ? 30 : 46), to: tube.root, by: 31).enumerated() {
                for k in 0..<(i.isMultiple(of: 2) ? 3 : 2) { sketch.add(tube.hatch(at: d + CGFloat(k) * 5, from: 0.92, to: 0.62, width: 1.7), inks.inner) }
            }
        }

        // Paw
        if metrics.hasFluff { sketch.add(PawArtist.fluff(metrics), pawTint, place) }
        sketch.add(palm, pawTint, place)
        // Which way is down, for something that has turned.
        func slip(_ local: CGAffineTransform, _ by: CGFloat) -> CGSize {
            let turn = atan2(local.b, local.a), v = CGPoint(x: cos(down) * by, y: sin(down) * by)
            return CGSize(width: v.x * cos(-turn) - v.y * sin(-turn), height: v.x * sin(-turn) + v.y * cos(-turn))
        }
        if treatment.isShaded {
            let s = slip(place, 7)
            sketch.add(crescent(palm, s.width, s.height), pawInks.shade, place)
        }
        if pose.claws > 0.05 { for t in toes { sketch.add(PawArtist.claw(metrics, out: min(pose.claws, 1.1)), Tint(0xEDE6D8), t) } }
        for t in toes {
            sketch.add(toe, pawTint, t)
            if treatment.isShaded {
                let s = slip(t, 4.6)
                sketch.add(crescent(toe, s.width, s.height).intersection(tipHalf), pawInks.shade, t)
            }
        }
        // Between the toes
        let length: CGFloat = palmDown ? 17 : 11
        for i in 0..<3 {
            let angle = (PawArtist.toeAngle(i, splay: splay, metrics) + PawArtist.toeAngle(i + 1, splay: splay, metrics)) / 2
            let outer: CGFloat = i == 1 ? 40 : 39, inner = outer - length
            sketch.add(pen(CGPoint(x: sin(angle) * outer, y: cos(angle) * outer), CGPoint(x: sin(angle) * (inner + outer) / 2, y: cos(angle) * (inner + outer) / 2),
                           CGPoint(x: sin(angle * 0.85) * inner, y: cos(angle * 0.85) * inner), treatment == .inked ? 3.4 : 2.6),
                       treatment.hasLines ? pawInks.line : palette.crease, place)
        }
        if palmDown {
            if treatment.isFurry || treatment == .inked {
                for (x, y, turn) in [(-20, -6, 0.25), (-9, 4, 0.1), (4, -4, -0.05), (15, 3, -0.15), (24, -9, -0.3), (-2, -18, 0)] as [(CGFloat, CGFloat, CGFloat)] where treatment.isFurry || abs(x) < 16 && y > -10 {
                    sketch.add(hair(9, 2), treatment == .inked ? pawInks.line : pawInks.tick, CGAffineTransform(translationX: x, y: y).rotated(by: .pi + turn).concatenating(place))
                }
            }
            return sketch.shapes
        }

        if treatment.isFurry {
            for (x, y, turn) in [(-27, -4, 0.5), (-25, 8, 0.7), (27, -4, -0.5), (25, 8, -0.7), (-8, -26, 0.2), (7, -27, -0.1)] as [(CGFloat, CGFloat, CGFloat)] {
                sketch.add(hair(8, 2), pawInks.tick, CGAffineTransform(translationX: x, y: y).rotated(by: .pi + turn).concatenating(place))
            }
        }
        for (path, local) in PawArtist.beans(splay: splay, metrics) {
            let full = local.concatenating(place)
            if treatment.hasLines { sketch.rim(path, treatment == .inked ? 1.8 : 1, treatment == .inked ? inks.line : palette.beans.darkened(by: 0.38).mixed(with: Tint(0x8A2348), 0.25), full) }
            sketch.add(path, palette.beans, full)
            let s = slip(full, path.boundingBoxOfPath.width > 25 ? 3.4 : 2.3)
            sketch.add(crescent(path, s.width, s.height), Tint(0x9A2450).faded(to: palette.beans.isDark ? 0.3 : 0.22), full)
        }
        // Light falls on the same side of every bean, however the toe points.
        let turn = atan2(place.b, place.a), shine = Tint(0xFFFFFF).faded(to: palette.beans.isDark ? 0.35 : 0.8)
        for t in toes {
            let center = CGPoint(x: 0, y: metrics.beanShift).applying(t)
            sketch.add(FaceArtist.ellipse(0, 0, 2.9, 1.9), shine, CGAffineTransform(translationX: center.x - metrics.bean.width * 0.17, y: center.y - metrics.bean.height * 0.24).rotated(by: -0.5))
        }
        let up = CGPoint(x: -8, y: -9).applying(CGAffineTransform(rotationAngle: -turn))
        sketch.add(FaceArtist.ellipse(0, 0, 5, 2.7), shine, CGAffineTransform(translationX: up.x, y: up.y - 4).rotated(by: -0.6 - turn).concatenating(place))
        return sketch.shapes
    }

    // MARK: Tail

    static func tail(_ treatment: Treatment, spine: [(point: CGPoint, heading: Double)], coat: Coat, transform: CGAffineTransform) -> [PawShape] {
        if treatment == .now { return TailArtist.shapes(along: spine, coat: coat, transform: transform) }
        let palette = coat.palette, inks = Inks(coat, treatment)
        var length: CGFloat = 0
        for i in 1..<spine.count { length += hypot(spine[i].point.x - spine[i - 1].point.x, spine[i].point.y - spine[i - 1].point.y) }
        let isFurry = treatment.isFurry
        let tube = Tube(root: length, end: 0) { d, across in
            let s = min(max(1 - d / length, 0), 1), at = s * CGFloat(spine.count - 1), i = min(Int(at), spine.count - 2), t = at - CGFloat(i)
            let a = spine[i], b = spine[i + 1], heading = a.heading + (b.heading - a.heading) * t
            let half = (11 + 6.5 * sin(min(s * 1.15, 1) * .pi * 0.62)) * across
            return CGPoint(x: a.point.x + (b.point.x - a.point.x) * t + cos(heading) * half, y: a.point.y + (b.point.y - a.point.y) * t - sin(heading) * half)
        }
        let tip = spine[spine.count - 1], left = tube.surface(0, -1), right = tube.surface(0, 1), radius = hypot(right.x - left.x, right.y - left.y) / 2
        let end = CGAffineTransform(translationX: tip.point.x, y: tip.point.y).rotated(by: -tip.heading)
        let cap = CGMutablePath()
        cap.addEllipse(in: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
        var brushes: [CGPath] = [cap]
        if isFurry {
            for (x, turn, long) in [(-9, 0.35, 17), (-3, 0.12, 24), (4, -0.12, 23), (10, -0.35, 16)] as [(CGFloat, CGFloat, CGFloat)] {
                var t = CGAffineTransform(translationX: x, y: 5).rotated(by: .pi + turn)
                brushes.append(tuft(length: long, width: 13, bend: 3).copy(using: &t)!)
            }
        }
        let fringe = isFurry ? tube.fringe(from: 14) : []
        let body = (0..<10).map { tube.piece(length * CGFloat($0) / 10, length * (CGFloat($0) / 10 + 0.12)) }
        var sketch = Sketch(transform: transform)
        if treatment.contour > 0 {
            for path in body + fringe { sketch.rim(path, treatment.contour, inks.line) }
            for path in brushes { sketch.rim(path, treatment.contour, inks.line, end) }
        }
        for path in body { sketch.add(path, inks.fur) }
        let (start, tint): (CGFloat, Tint) = if let patches = palette.patches { (0.26, patches.dark) }
            else if let stripe = palette.stripe { (0.2, palette.mitten ?? stripe) } else { (0.28, palette.mitten ?? palette.fur) }
        for path in fringe { sketch.add(path, inks.fur) }
        if let patches = palette.patches { sketch.add(tube.piece(length * 0.5, length * 0.7), patches.warm) }
        if let stripe = palette.stripe {
            for d in stride(from: length * 0.34, to: length - 8, by: length * 0.15) {
                sketch.add(tube.piece(d, d + length * 0.065), stripe)
                if isFurry { for (i, a) in [CGFloat(-0.7), -0.2, 0.3, 0.75].enumerated() { sketch.add(tube.spike(at: d + 1, across: a, length: i.isMultiple(of: 2) ? 7 : 10, width: 0.5), stripe) } }
            }
        }
        sketch.add(tube.piece(0, length * start), tint)
        for path in fringe where isFurry && path.boundingBoxOfPath.intersects(CGRect(x: tip.point.x - 1, y: tip.point.y - 1, width: 2, height: 2)) { sketch.add(path, tint) }
        for path in brushes { sketch.add(path, tint, end) }
        if isFurry { for (i, a) in [CGFloat(-0.75), -0.3, 0.2, 0.7].enumerated() { sketch.add(tube.spike(at: length * start + 1, across: a, length: i.isMultiple(of: 2) ? 13 : 9, width: 0.55), inks.fur) } }
        if treatment.isShaded {
            sketch.add(tube.side(1, inset: 0.6), inks.shade)
            sketch.add(tube.side(-1, inset: 0.3), inks.light)
        }
        if isFurry {
            for (i, d) in stride(from: CGFloat(24), to: length - 8, by: 15).enumerated() { sketch.add(tube.hair(at: d, across: [CGFloat(-0.35), 0.4, 0][i % 3], length: 9, width: 1.8), d < length * start ? tint.darkened(by: 0.12) : inks.tick) }
        }
        if treatment == .inked {
            for d in stride(from: CGFloat(20), to: length, by: 30) { for k in 0..<2 { sketch.add(tube.hatch(at: d + CGFloat(k) * 5, from: 0.9, to: 0.45, width: 1.6), inks.inner) } }
        }
        return sketch.shapes
    }

    // MARK: Parts that never change shape

    private static let nosePath = FaceArtist.rounded([CGPoint(x: -9, y: 16), CGPoint(x: 9, y: 16), CGPoint(x: 0, y: 26)], radius: 3.2)

    /// Three locks on each cheek, and a cowlick.
    private static let furryHead: CGPath = {
        let half = CGMutablePath()
        half.move(to: CGPoint(x: -0.5, y: -59))
        half.addLine(to: CGPoint(x: 0, y: -59))
        half.addCurve(to: CGPoint(x: 74, y: 12), control1: CGPoint(x: 47, y: -59), control2: CGPoint(x: 74, y: -24))
        for (tip, bulge, notch, under) in [((85, 29), (76, 23), (73, 29), (80, 31)), ((80, 45), (75, 38), (65, 42), (73, 46)), ((64, 57), (65, 51), (50, 50.5), (57, 56))]
            as [((CGFloat, CGFloat), (CGFloat, CGFloat), (CGFloat, CGFloat), (CGFloat, CGFloat))] {
            half.addQuadCurve(to: CGPoint(x: tip.0, y: tip.1), control: CGPoint(x: bulge.0, y: bulge.1))
            half.addQuadCurve(to: CGPoint(x: notch.0, y: notch.1), control: CGPoint(x: under.0, y: under.1))
        }
        half.addCurve(to: CGPoint(x: 0, y: 57), control1: CGPoint(x: 38, y: 55), control2: CGPoint(x: 20, y: 57))
        half.addLine(to: CGPoint(x: -0.5, y: 57))
        half.closeSubpath()
        var mirror = CGAffineTransform(scaleX: -1, y: 1)
        var path = half.union(half.copy(using: &mirror)!)
        for (x, turn, length) in [(-5, -0.55, 13), (0, -0.05, 18), (5, 0.5, 13)] as [(CGFloat, CGFloat, CGFloat)] {
            var t = CGAffineTransform(translationX: x, y: -52).rotated(by: turn)
            path = path.union(tuft(length: length, width: 12, bend: 2).copy(using: &t)!)
        }
        return path
    }()

    /// A sharper tip, and longer fur on the outside.
    private static let furryEar = FaceArtist.rounded([CGPoint(x: -42, y: 6), CGPoint(x: 14.5, y: -60), CGPoint(x: 23, y: 26)], radius: 5.5)

    private static let furryEarShade = crescent(furryEar, 6, 2)
    private static let tipHalf = CGPath(rect: CGRect(x: -40, y: -3, width: 80, height: 60), transform: nil)
    private static let headShade = crescent(FaceArtist.head, 5, 10)
    private static let furryShade = furryHead.subtracting(moved(FaceArtist.head, -5, -10)).intersection(CGPath(rect: CGRect(x: -100, y: -14, width: 200, height: 120), transform: nil))
    /// A soft sheen on the brow, away from the shadow.
    private static let headLight = crescent(FaceArtist.head, -4, -6)
    private static let puffShade = crescent(FaceArtist.ellipse(10, 32, 16, 12), 1.5, 4).subtracting(FaceArtist.ellipse(-10, 32, 16, 12))
    private static let earHollow = FaceArtist.innerEar.subtracting(moved(FaceArtist.innerEar, -5, 9))
    /// The outer rim of the right ear.
    private static let earShade = FaceArtist.earShape.subtracting(moved(FaceArtist.earShape, -6, -2))
}

// MARK: Pen strokes

private func moved(_ path: CGPath, _ x: CGFloat, _ y: CGFloat) -> CGPath {
    var t = CGAffineTransform(translationX: x, y: y)
    return path.copy(using: &t) ?? path
}

/// What is left at one side of a shape when it slides out from under itself.
private func crescent(_ path: CGPath, _ x: CGFloat, _ y: CGFloat) -> CGPath { path.subtracting(moved(path, -x, -y)) }

private func curve(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, width: (CGFloat) -> CGFloat) -> CGPath {
    var left: [CGPoint] = [], right: [CGPoint] = []
    for i in 0...14 {
        let t = CGFloat(i) / 14, u = 1 - t
        let p = CGPoint(x: u*u*a.x + 2*u*t*c.x + t*t*b.x, y: u*u*a.y + 2*u*t*c.y + t*t*b.y)
        let d = CGVector(dx: u*(c.x - a.x) + t*(b.x - c.x), dy: u*(c.y - a.y) + t*(b.y - c.y)), n = max(hypot(d.dx, d.dy), 0.001), half = width(t) / 2
        left.append(CGPoint(x: p.x - d.dy / n * half, y: p.y + d.dx / n * half))
        right.append(CGPoint(x: p.x + d.dy / n * half, y: p.y - d.dx / n * half))
    }
    let path = CGMutablePath()
    path.addLines(between: left + right.reversed())
    path.closeSubpath()
    return path
}

/// Presses down in the middle. A blunt one hardly thins toward its ends.
private func pen(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ width: CGFloat, isBlunt: Bool = false) -> CGPath {
    let path = curve(a, c, b) { width * (isBlunt ? 0.62 + 0.38 * sin(.pi * $0) : max(sin(.pi * $0), 0).squareRoot()) }
    guard isBlunt else { return path }
    let all = CGMutablePath(), r = width * 0.31
    all.addPath(path)
    for p in [a, b] { all.addArc(center: p, radius: r, startAngle: 0, endAngle: -2 * .pi, clockwise: true); all.closeSubpath() }
    return all
}

/// Wide where it starts, and ends in a point.
private func wedge(from a: CGPoint, via c: CGPoint, to b: CGPoint, _ width: CGFloat) -> CGPath {
    curve(a, c, b) { width * (1 - $0 * $0) * (0.72 + 0.56 * $0 * (1 - $0) * 2) }
}

/// A lock of fur standing on the origin, pointing up.
private func tuft(length: CGFloat, width: CGFloat, bend: CGFloat) -> CGPath {
    let path = CGMutablePath(), r = width / 2
    path.move(to: CGPoint(x: -r, y: 3))
    path.addQuadCurve(to: CGPoint(x: bend, y: -length), control: CGPoint(x: -r * 0.7, y: -length * 0.5))
    path.addQuadCurve(to: CGPoint(x: r, y: 3), control: CGPoint(x: r * 1.05, y: -length * 0.4))
    path.closeSubpath()
    return path
}

/// One stroke of the brush, from the origin up.
private func hair(_ length: CGFloat, _ width: CGFloat) -> CGPath {
    wedge(from: .zero, via: CGPoint(x: -length * 0.12, y: -length * 0.5), to: CGPoint(x: length * 0.1, y: -length), width)
}

/// Something long that bends: an arm or a tail. Distances run back from its
/// end, so whatever is drawn on it stays put on the fur as it moves.
private struct Tube {
    let root, end: CGFloat
    let surface: (CGFloat, CGFloat) -> CGPoint

    func piece(_ from: CGFloat, _ to: CGFloat) -> CGPath {
        let steps = (0...12).map { from + (to - from) * CGFloat($0) / 12 }
        return polygon(steps.map { surface($0, -1) } + steps.reversed().map { surface($0, 1) })
    }

    /// Along one side, where the light doesn't reach, or where it does.
    func side(_ side: CGFloat, inset: CGFloat, from: CGFloat? = nil, to: CGFloat? = nil, isTapered: Bool = false) -> CGPath {
        let near = from ?? end, far = to ?? root
        let steps = (0...50).map { near + (far - near) * CGFloat($0) / 50 }
        return polygon(steps.map { surface($0, side) } + steps.reversed().map { surface($0, side * (1 - inset * min(1, ($0 - (isTapered ? near : end)) / 40))) })
    }

    /// Tabby stripes from alternate sides, and a short one opposite.
    func bands(from first: CGFloat, every: CGFloat, thickness: CGFloat, isJagged: Bool) -> [CGPath] {
        stride(from: first, to: root - 8, by: every).enumerated().flatMap { i, d -> [CGPath] in
            let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1
            return [band(d, side, reach: i % 3 == 1 ? 1.15 : 1.4, thickness, isJagged), band(d + every * 0.42, -side, reach: 0.55, thickness * 0.66, isJagged)]
        }
    }

    /// A jagged one ends in locks of fur on the side toward the paw.
    private func band(_ d: CGFloat, _ side: CGFloat, reach: CGFloat, _ thickness: CGFloat, _ isJagged: Bool) -> CGPath {
        var upper: [CGPoint] = [], lower: [CGPoint] = []
        let steps = 20, teeth = reach > 1 ? 4.0 : 2.0
        for k in 0...steps {
            let t = sin(CGFloat(k) / CGFloat(steps) * .pi / 2), across = side * (1 - reach * t), half = thickness * max(1 - t * t, 0).squareRoot()
            let along = (t * teeth).truncatingRemainder(dividingBy: 1), tooth = isJagged ? 0.9 * (along < 0.7 ? along / 0.7 : (1 - along) / 0.3) - 0.25 : 0
            upper.append(surface(d - 6 * t + half, across))
            lower.append(surface(d - 6 * t - half * (1 + tooth), across))
        }
        return polygon(upper + lower.reversed())
    }

    /// Fur sticking out along both sides, lying toward the end.
    func fringe(from first: CGFloat) -> [CGPath] {
        stride(from: first, to: root - 6, by: 21).enumerated().map { i, d in
            let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1, far = [CGFloat(0.13), 0.19, 0.1, 0.17, 0.12][i % 5]
            let a = surface(d + 15, side * 0.97), b = surface(d - 1, side * 0.96), tip = surface(d - 9, side * (1 + far)), c = surface(d + 2, side * (1.02 + far * 0.8))
            let path = CGMutablePath()
            path.move(to: a)
            path.addQuadCurve(to: tip, control: c)
            path.addQuadCurve(to: b, control: surface(d - 5, side * (1 + far * 0.35)))
            path.addLine(to: surface(d, side * 0.7))
            path.closeSubpath()
            return path
        }
    }

    /// A lock lying along the surface; `width` is a share of the tube's half.
    func spike(at d: CGFloat, across: CGFloat, length: CGFloat, width: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: surface(d + 3, across - width / 2))
        path.addQuadCurve(to: surface(d - length, across + width * 0.15), control: surface(d - length * 0.5, across - width * 0.4))
        path.addQuadCurve(to: surface(d + 3, across + width / 2), control: surface(d - length * 0.4, across + width * 0.5))
        path.closeSubpath()
        return path
    }

    func hair(at d: CGFloat, across: CGFloat, length: CGFloat, width: CGFloat) -> CGPath {
        wedge(from: surface(d, across), via: surface(d - length * 0.5, across + 0.05), to: surface(d - length, across + 0.02), width)
    }

    func hatch(at d: CGFloat, from: CGFloat, to: CGFloat, width: CGFloat) -> CGPath {
        pen(surface(d, from), surface(d - 1.5, (from + to) / 2), surface(d - 4, to), width)
    }

    private func polygon(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points)
        path.closeSubpath()
        return path
    }
}
