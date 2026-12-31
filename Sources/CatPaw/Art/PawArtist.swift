import CoreGraphics

/// A filled path. The same list of shapes drives the live layers, the
/// settings previews, the icon and the test renders.
struct PawShape {
    var path: CGPath
    var tint: Tint
}

/// Turns a pose into vector shapes, back to front.
///
/// Arm and paw share one centreline, so the wrist bends like a joint and the
/// limb widens into the palm with no seam.
enum PawArtist {
    /// With `palmDown` you see the back of the paw: fur and knuckles, no beans.
    /// `curl` closes the toes over something, up to 1. `fold` bends the arm and the wrist around it, in
    /// radians, and `root` is how deep the arm starts if not behind the edge.
    /// `limb` is for an arm that bends in its own way.
    static func shapes(for pose: Pose, shoulder: Double = 0, coat: Coat, style: PawStyle, costume: Costume? = nil, palmDown: Bool = false, curl: Double = 0,
                       fold: Double = 0, root: Double? = nil, limb bent: Limb? = nil, flex: PawFlex = PawFlex(), transform: CGAffineTransform) -> [PawShape] {
        let palette = coat.palette, fur = palette.fur, isTiger = coat == .tiger
        var pose = pose
        pose.splay += flex.splay
        pose.bow += flex.bow
        let pawTint = palette.mitten ?? fur
        let metrics = isTiger ? TigerArtist.paw : style.metrics
        let limb = bent ?? Limb(pose: pose, shoulder: shoulder, fold: fold, root: root, metrics: metrics)
        let tube = Tube(root: limb.joints[0].distance, end: -30, surface: limb.surface(at:across:))
        // A tiger is drawn larger, but not with a thicker pen.
        let line = fur.outline, outline = Sketch.outline / coat.size
        // Between the toes: a dark line would drown in dark fur, and look dirty on a white mitten.
        let crease = palette.mitten.map { $0.isDark ? $0.lightened(by: 0.3) : palette.crease.darkened(by: 0.3).mixed(with: Tint(0x8A4A62), 0.35) }
            ?? (fur.isDark ? fur.lightened(by: 0.34) : line)
        let isDressed = costume == .santa && !isTiger, cloth = Self.cloth, trim = Self.trim
        var sketch = Sketch(transform: transform)

        // Toes can't be fanned out and closed at once.
        let splay = CGFloat(min(max(pose.splay, -1.2), 1.3 * (1 - curl)))
        let place = limb.pawTransform(pose)
        let toes = (0..<4).map { toe($0, splay: splay, curl: curl, trail: flex.trail, metrics).concatenating(place) }
        let toe = ellipse(metrics.toe), palm = palm(metrics), sleeve = limb.sleeve()

        // The outline of the whole, then the whole on top: no lines at the
        // joins. A little low, so that it is heavier underneath.
        let sag = CGAffineTransform(translationX: 0.25, y: outline * 0.25)
        sketch.rim(limb.outline(sleeveOnly: false), line, sag, by: outline)
        // A mitten has an outline of its own colour.
        let pawLine = pawTint.outline
        if palette.mitten != nil { sketch.rim(limb.mitten(), pawLine, sag, by: outline) }
        if metrics.hasFluff { sketch.rim(fluff(metrics), pawLine, place.concatenating(sag), by: outline) }
        sketch.rim(palm, pawLine, place.concatenating(sag), by: outline)
        for t in toes { sketch.rim(toe, pawLine, t.concatenating(sag), by: outline) }

        sketch.add(limb.outline(sleeveOnly: palette.mitten != nil), fur)
        if let stripe = palette.stripe {
            let bands = isTiger ? tube.bands(from: 8, every: 25, thickness: 5.5) : tube.bands(from: palette.mitten == nil ? 14 : 34, every: 31, thickness: 6.2)
            for path in bands { sketch.add(path, stripe) }
        }
        if let patches = palette.patches {
            for (i, path) in limb.patches().enumerated() { sketch.add(path, i.isMultiple(of: 2) ? patches.warm : patches.dark) }
        }
        if let mitten = palette.mitten { sketch.add(limb.mitten(), mitten) }
        // The light stays where it is on the screen, whichever edge the arm comes from.
        let edge = atan2(transform.b, transform.a), down = Tube.lightAngle - edge, dark = Tube.darkSide(in: transform)
        if palette.mitten == nil {
            sketch.add(tube.side(dark, inset: 0.22), fur.shade)
        } else {
            sketch.add(tube.side(dark, inset: 0.22, from: 25), fur.shade)
            sketch.add(tube.side(dark, inset: 0.22, to: 25), pawTint.shade)
        }
        sketch.add(tube.side(-dark, inset: 0.1, from: 20, isTapered: true), fur.light)
        if isDressed {
            let arm = Tube(root: tube.root, end: 40) { limb.surface(at: $0, across: $1 * 1.16) }
            sketch.rim(sleeve.cloth, cloth.outline)
            sketch.rim(sleeve.trim, trim.outline)
            sketch.add(sleeve.cloth, cloth)
            sketch.add(arm.side(dark, inset: 0.22), cloth.shade)
            sketch.add(arm.side(-dark, inset: 0.1, isTapered: true), cloth.light)
            sketch.add(sleeve.trim, trim)
        }

        if metrics.hasFluff { sketch.add(fluff(metrics), pawTint, place) }
        sketch.add(palm, pawTint, place)
        /// Which way shadows fall on something that has turned.
        func slip(_ local: CGAffineTransform, _ by: CGFloat) -> CGSize {
            let turn = down - atan2(local.b, local.a)
            return CGSize(width: cos(turn) * by, height: sin(turn) * by)
        }
        // None where it joins the arm: that would look like a seam.
        let shadow = slip(place, 7)
        sketch.add(crescent(palm, shadow.width, max(shadow.height, 0)), pawTint.shade, place)
        // A tiger doesn't bother to put them away.
        let claws = isTiger ? max(pose.claws, 0.8) : pose.claws
        if claws > 0.05 {
            let claw = claw(metrics, out: min(claws, 1.1))
            for t in toes { sketch.rim(claw, pawLine, t, by: outline * 0.8) }
            for t in toes { sketch.add(claw, Tint(0xEDE6D8), t) }
        }
        for t in toes {
            sketch.add(toe, pawTint, t)
            // Pointing up, a toe has its shadow where it joins the paw: none.
            let toward = slip(t, 1).height, s = slip(t, 4.6 * min(max(toward * 2 + 0.4, 0), 1))
            if toward > -0.19 { sketch.add(crescent(toe, s.width, s.height).intersection(tipHalf), pawTint.shade, t) }
        }
        // Without beans, they are all that tells the toes apart.
        let length: CGFloat = palmDown ? 17 : 11
        for i in 0..<3 {
            let angle = (toeAngle(i, splay: splay, metrics) + toeAngle(i + 1, splay: splay, metrics)) / 2 + flex.trail
            // The gap between toes hardly moves as they spread; stay just inside it.
            let outer: CGFloat = i == 1 ? 40 : 39, inner = outer - length, middle = (inner + outer) / 2
            sketch.add(pen(CGPoint(x: sin(angle) * outer, y: cos(angle) * outer), CGPoint(x: sin(angle) * middle, y: cos(angle) * middle),
                           CGPoint(x: sin(angle * 0.85) * inner, y: cos(angle * 0.85) * inner), 2.3), crease, place)
        }
        if palmDown {
            // The back of the paw: light on the knuckles, and short fur.
            let knuckle = slip(place, -5)
            for t in toes {
                let center = CGPoint(x: 0, y: -2).applying(t).applying(place.inverted())
                sketch.add(ellipse(CGSize(width: 13, height: 8)), pawTint.light, CGAffineTransform(translationX: center.x + knuckle.width, y: center.y + knuckle.height)
                    .rotated(by: atan2(knuckle.height, knuckle.width) + .pi / 2).concatenating(place))
            }
            let tick = pawTint.isDark ? pawTint.lightened(by: 0.2) : palette.mitten == nil ? palette.stripe.map { fur.mixed(with: $0, 0.75) } ?? fur.darkened(by: 0.13) : pawTint.darkened(by: 0.13)
            for path in backHairs { sketch.add(path, tick, place) }
            return sketch.shapes
        }

        for (path, local) in beans(splay: splay, flex: flex, metrics) {
            let full = local.concatenating(place), s = slip(full, path.boundingBoxOfPath.width > 25 ? 3.4 : 2.3)
            sketch.rim(path, palette.beans.darkened(by: 0.38).mixed(with: Tint(0x8A2348), 0.25), full, by: 1)
            sketch.add(path, palette.beans, full)
            sketch.add(crescent(path, s.width, s.height), Tint(0x9A2450).faded(to: (palette.beans.isDark ? 0.3 : 0.22) * Sketch.depth), full)
        }
        // Light falls on the same side of every bean, however the toe points.
        let shine = Tint(0xFFFFFF).faded(to: (palette.beans.isDark ? 0.35 : 0.8) * Sketch.depth), turn = atan2(place.b, place.a)
        for t in toes {
            let center = CGPoint(x: 0.6 * flex.beans.x, y: metrics.beanShift + 0.6 * flex.beans.y).applying(t)
            let up = CGPoint(x: -metrics.bean.width * 0.17, y: -metrics.bean.height * 0.24).applying(CGAffineTransform(rotationAngle: -edge))
            sketch.add(ellipse(CGSize(width: 5.8, height: 3.8)), shine, CGAffineTransform(translationX: center.x + up.x, y: center.y + up.y).rotated(by: -0.5 - edge))
            // Jelly catches the light twice.
            if metrics.hasShine { sketch.add(ellipse(CGSize(width: 2.6, height: 2.6)), shine, CGAffineTransform(translationX: center.x - up.x, y: center.y - up.y)) }
        }
        let up = CGPoint(x: -8, y: -9).applying(CGAffineTransform(rotationAngle: -turn - edge))
        sketch.add(ellipse(CGSize(width: 10, height: 5.4)), shine, CGAffineTransform(translationX: up.x + flex.beans.x, y: up.y - 4 + flex.beans.y).rotated(by: -0.6 - turn - edge).concatenating(place))
        if metrics.hasShine { sketch.add(ellipse(CGSize(width: 4.4, height: 4.4)), shine, CGAffineTransform(translationX: -up.x * 1.1 + flex.beans.x, y: -up.y * 0.6 - 5 + flex.beans.y).concatenating(place)) }
        return sketch.shapes
    }

    private static let cloth = Tint(0xD93A3F), trim = Tint(0xFBF8F3)
    static let clothTints = [cloth, cloth.outline, cloth.shade, cloth.light], trimTints = [trim.outline, trim]

    /// All that belongs to the paw and not to the arm, or that and its outline and claws.
    static func silhouette(for pose: Pose, limb: Limb, curl: Double, coat: Coat, style: PawStyle, isWhole: Bool) -> CGPath {
        let metrics = coat == .tiger ? TigerArtist.paw : style.metrics, place = limb.pawTransform(pose)
        let splay = CGFloat(min(max(pose.splay, -1.2), 1.3 * (1 - curl)))
        let grown: CGFloat = isWhole ? 4 : 0, claws = isWhole && coat == .tiger ? 2 * metrics.claw : 0, scale = 1 + grown * 0.015
        let wide = CGAffineTransform(scaleX: scale, y: scale)
        let toes = (0..<4).map { (ellipse(CGSize(width: metrics.toe.width + grown, height: metrics.toe.height + grown + claws)), toe($0, splay: splay, curl: curl, metrics)) }
        let parts = [(palm(metrics), wide)] + toes + (metrics.hasFluff ? [(fluff(metrics), wide)] : [])
        let all = CGMutablePath()
        for part in parts { all.addPath(part.0, transform: part.1.concatenating(place)) }
        return all
    }

    private static let backHairs = [(-19, -4, 0.3), (-8, 5, 0.12), (4, -3, -0.05), (15, 4, -0.18), (22, -8, -0.32)].map { (x: CGFloat, y: CGFloat, turn: CGFloat) in
        var t = CGAffineTransform(translationX: x, y: y).rotated(by: .pi + turn)
        return hair(8.5, 2).copy(using: &t)!
    }
    private static let tipHalf = CGPath(rect: CGRect(x: -40, y: -3, width: 80, height: 60), transform: nil)

    /// How opaque a fresh print is.
    static let printStrength: CGFloat = 0.6

    /// The mark the paw leaves: only its beans touch the ground.
    static func print(for pose: Pose, shoulder: Double = 0, coat: Coat, style: PawStyle,
                      transform: CGAffineTransform) -> [PawShape] {
        let metrics = (coat == .tiger ? TigerArtist.paw : style.metrics)
        let paw = Limb(pose: pose, shoulder: shoulder, metrics: metrics).pawTransform(pose)
        // Darker than the beans, which can be too pale to see on a white window.
        let tint = coat.palette.beans.darkened(by: 0.25)
        return beans(splay: CGFloat(min(max(pose.splay, -1.2), 1.3)), metrics).compactMap { path, local in
            var full = local.concatenating(paw).concatenating(transform)
            return path.copy(using: &full).map { PawShape(path: $0, tint: tint) }
        }
    }

    static let scratchStrength: CGFloat = 0.7

    /// Four thin lines, one per claw. Each has a pale edge, so that they show
    /// on dark windows too.
    static func scratches(_ scratch: Scratch, coat: Coat, style: PawStyle, transform: CGAffineTransform) -> [PawShape] {
        guard scratch.poses.count > 1 else { return [] }
        let metrics = (coat == .tiger ? TigerArtist.paw : style.metrics)
        let paws = scratch.poses.map { ($0, Limb(pose: $0, shoulder: scratch.shoulder, metrics: metrics).pawTransform($0)) }
        let lines = (0..<4).map { i in
            tapered(paws.map { pose, paw in
                let tip = CGPoint(x: 1, y: metrics.toe.height / 2 + metrics.claw * min(pose.claws, 1.1) - 1.5)
                return tip.applying(toe(i, splay: CGFloat(min(max(pose.splay, -1.2), 1.3)), metrics).concatenating(paw))
            }, width: 2.6)
        }
        return [(CGFloat(1.1), Tint(0xFFFFFF)), (0, Tint(0x7A716A))].flatMap { offset, tint in
            lines.compactMap { line in
                var full = transform.concatenating(CGAffineTransform(translationX: offset, y: offset))
                return line.copy(using: &full).map { PawShape(path: $0, tint: tint) }
            }
        }
    }

    /// A line that starts and ends in a point.
    private static func tapered(_ points: [CGPoint], width: CGFloat) -> CGPath {
        var left: [CGPoint] = [], right: [CGPoint] = []
        for (i, point) in points.enumerated() {
            let a = points[max(i - 1, 0)], b = points[min(i + 1, points.count - 1)]
            let length = max(hypot(b.x - a.x, b.y - a.y), 0.001)
            let half = width / 2 * max(sin(.pi * CGFloat(i) / CGFloat(points.count - 1)), 0).squareRoot()
            let across = CGVector(dx: -(b.y - a.y) / length * half, dy: (b.x - a.x) / length * half)
            left.append(CGPoint(x: point.x + across.dx, y: point.y + across.dy))
            right.append(CGPoint(x: point.x - across.dx, y: point.y - across.dy))
        }
        let path = CGMutablePath()
        path.addLines(between: left + right.reversed())
        path.closeSubpath()
        return path
    }

    // MARK: Paw parts, with the palm's centre at the origin and toes toward +y

    private static func toeAngle(_ i: Int, splay: CGFloat, _ m: PawStyle.Metrics) -> CGFloat {
        [-m.outerAngle, -m.innerAngle, m.innerAngle, m.outerAngle][i] * (1 + 0.15 * splay)
    }

    private static func toe(_ i: Int, splay: CGFloat, curl: CGFloat = 0, trail: CGFloat = 0, _ m: PawStyle.Metrics) -> CGAffineTransform {
        let rest = toeAngle(i, splay: splay, m), angle = rest + trail
        let distance = (i == 1 || i == 2 ? m.innerDistance : m.outerDistance) + 4 * splay - 3 * curl
        // Bent toes are seen from above, so they look shorter, and turn inward.
        return CGAffineTransform(translationX: sin(angle) * distance, y: cos(angle) * distance)
            .rotated(by: -rest * (0.72 - 0.75 * curl) - trail * 1.5).scaledBy(x: 1, y: 1 - 0.14 * curl)
    }

    private static func beans(splay: CGFloat, flex: PawFlex = PawFlex(), _ m: PawStyle.Metrics) -> [(CGPath, CGAffineTransform)] {
        // Jelly: small ones have less room to slip.
        let flat = 1 + 0.12 * flex.press
        let bean = ellipse(CGSize(width: m.bean.width, height: m.bean.height + 1.5 * splay))
        return (0..<4).map { i in
            (bean, CGAffineTransform(translationX: 0.6 * flex.beans.x, y: m.beanShift + 0.6 * flex.beans.y).scaledBy(x: flat, y: flat)
                .concatenating(toe(i, splay: splay, trail: flex.trail, m)))
        } + [(m.hasHeartPad ? heart : pad,
              CGAffineTransform(translationX: flex.beans.x, y: m.padShift + flex.beans.y).scaledBy(x: m.padScale * flat, y: m.padScale * flat))]
    }

    /// Slides out from behind the toe.
    private static func claw(_ m: PawStyle.Metrics, out: CGFloat) -> CGPath {
        let root = m.toe.height / 2 - 6, tip = m.toe.height / 2 + m.claw * out
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -4, y: root))
        path.addQuadCurve(to: CGPoint(x: 1.5, y: tip), control: CGPoint(x: -3.6, y: tip - 4))
        path.addQuadCurve(to: CGPoint(x: 4, y: root), control: CGPoint(x: 4.4, y: tip - 6))
        path.closeSubpath()
        return path
    }

    private static func ellipse(_ size: CGSize) -> CGPath {
        CGPath(ellipseIn: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height),
               transform: nil)
    }

    private static func palm(_ m: PawStyle.Metrics) -> CGPath {
        let w = m.palm, top = -m.palmTop
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: top))
        path.addCurve(to: CGPoint(x: w, y: 4), control1: CGPoint(x: w * m.cheek, y: top), control2: CGPoint(x: w, y: -16))
        path.addCurve(to: CGPoint(x: 0, y: 32), control1: CGPoint(x: w, y: 23), control2: CGPoint(x: w * 0.6, y: 32))
        path.addCurve(to: CGPoint(x: -w, y: 4), control1: CGPoint(x: -w * 0.6, y: 32), control2: CGPoint(x: -w, y: 23))
        path.addCurve(to: CGPoint(x: 0, y: top), control1: CGPoint(x: -w, y: -16), control2: CGPoint(x: -w * m.cheek, y: top))
        path.closeSubpath()
        return path
    }

    /// Rounded puffs along both cheeks, like the edge of a cloud.
    private static func fluff(_ m: PawStyle.Metrics) -> CGPath {
        let path = CGMutablePath()
        for side in [CGFloat(-1), 1] {
            for (inset, y, radius) in [(9, 1, 13), (12, -14, 13), (19, -28, 12)] as [(CGFloat, CGFloat, CGFloat)] {
                path.addEllipse(in: CGRect(x: side * (m.palm - inset) - radius, y: y - radius,
                                           width: radius * 2, height: radius * 2))
            }
        }
        return path
    }

    /// The big bean: a soft triangle with three lobes along its base.
    private static let pad: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 9))
        path.addCurve(to: CGPoint(x: 20, y: -9), control1: CGPoint(x: 10, y: 9), control2: CGPoint(x: 20, y: 0))
        path.addCurve(to: CGPoint(x: 7.5, y: -17), control1: CGPoint(x: 20, y: -18), control2: CGPoint(x: 13, y: -20))
        path.addCurve(to: CGPoint(x: -7.5, y: -17), control1: CGPoint(x: 3, y: -14.5), control2: CGPoint(x: -3, y: -14.5))
        path.addCurve(to: CGPoint(x: -20, y: -9), control1: CGPoint(x: -13, y: -20), control2: CGPoint(x: -20, y: -18))
        path.addCurve(to: CGPoint(x: 0, y: 9), control1: CGPoint(x: -20, y: 0), control2: CGPoint(x: -10, y: 9))
        path.closeSubpath()
        return path
    }()

    /// Points toward the toes, so it is upright when the paw hangs down.
    private static let heart: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 12))
        path.addCurve(to: CGPoint(x: 20, y: -8), control1: CGPoint(x: 5, y: 11), control2: CGPoint(x: 20, y: 3))
        path.addCurve(to: CGPoint(x: 0, y: -12), control1: CGPoint(x: 20, y: -21), control2: CGPoint(x: 5, y: -23))
        path.addCurve(to: CGPoint(x: -20, y: -8), control1: CGPoint(x: -5, y: -23), control2: CGPoint(x: -20, y: -21))
        path.addCurve(to: CGPoint(x: 0, y: 12), control1: CGPoint(x: -20, y: 3), control2: CGPoint(x: -5, y: 11))
        path.closeSubpath()
        return path
    }()
}

/// The arm's centreline from shoulder to palm, with a width at every point.
struct Limb {
    struct Joint {
        var point: CGPoint
        /// Heading: 0 points along +y, positive turns toward +x.
        var angle: CGFloat
        /// Distance back toward the shoulder from the wrist; negative in the paw.
        var distance: CGFloat
        /// How far it can go toward either side before it would cross itself, in a tight bend.
        var room = (left: CGFloat.infinity, right: CGFloat.infinity)
    }

    private(set) var joints: [Joint] = []
    private let metrics: PawStyle.Metrics
    /// Whether it may bend more tightly than it is wide.
    private var isSupple = false

    private static let pawLength: CGFloat = 40
    /// How far above the wrist a mitten ends.
    private static let cuff: CGFloat = 20

    init(pose: Pose, shoulder: Double, fold: Double = 0, root rootDepth: Double? = nil, metrics: PawStyle.Metrics) {
        self.metrics = metrics
        let palm = CGPoint(x: pose.x + shoulder, y: pose.y)
        let root = CGPoint(x: shoulder, y: min(rootDepth ?? -Reach.shoulderDepth, palm.y - Self.pawLength - (rootDepth == nil ? 30 : 8)))
        let swing = atan2(palm.x - root.x, palm.y - root.y)
        let heading = swing * 1.12 + pose.wrist + fold

        // The paw's own centreline curves from the arm's heading into its own.
        let armHeading = swing * 1.12 + pose.wrist * 0.25 + fold * 0.62
        // A folded arm keeps its length, and goes out and around.
        let folded = min(abs(fold) / 2, 1)
        let paw = Self.paw(at: palm, from: armHeading, to: heading)
        let wrist = paw[0].point

        let length = max(hypot(wrist.x - root.x, wrist.y - root.y), 1)
        let bend = pose.bow * (min(70, length * 0.3) + 18 * folded)
        let out = max(length * 0.4, 62 * folded), back = max(length * 0.34, 78 * folded)
        let normal = CGVector(dx: cos(swing), dy: -sin(swing))
        let c1 = CGPoint(x: root.x + sin(swing * 0.3) * out + normal.dx * bend,
                         y: root.y + cos(swing * 0.3) * out + normal.dy * bend)
        let c2 = CGPoint(x: wrist.x - sin(armHeading) * back + normal.dx * bend * 0.35,
                         y: wrist.y - cos(armHeading) * back + normal.dy * bend * 0.35)

        join(root, c1, c2, to: paw)
    }

    /// Leaves `root` toward `out`, and comes to the palm from wherever `armHeading` says, `back` units before the wrist.
    init(root: CGPoint, out: CGPoint, palm: CGPoint, heading: CGFloat, armHeading: CGFloat, back: CGFloat, metrics: PawStyle.Metrics) {
        self.metrics = metrics
        isSupple = true
        let paw = Self.paw(at: palm, from: armHeading, to: heading), wrist = paw[0].point
        join(root, out, CGPoint(x: wrist.x - sin(armHeading) * back, y: wrist.y - cos(armHeading) * back), to: paw)
        giveRoom()
    }

    private mutating func giveRoom() {
        var left = [CGFloat](repeating: .infinity, count: joints.count), right = left
        for i in joints.indices.dropFirst() {
            let length = joints[i - 1].distance - joints[i].distance
            let turn = remainder(joints[i].angle - joints[i - 1].angle, 2 * .pi), radius = length / max(abs(turn), 0.0001)
            for k in [i - 1, i] { if turn > 0 { right[k] = min(right[k], radius) } else { left[k] = min(left[k], radius) } }
        }
        // Further from the bend there is more again.
        func spread(_ room: inout [CGFloat]) {
            for i in room.indices.dropFirst() { room[i] = min(room[i], room[i - 1] + joints[i - 1].distance - joints[i].distance) }
            for i in room.indices.dropLast().reversed() { room[i] = min(room[i], room[i + 1] + joints[i].distance - joints[i + 1].distance) }
        }
        spread(&left)
        spread(&right)
        for i in joints.indices { joints[i].room = (left[i], right[i]) }
    }

    private static func paw(at palm: CGPoint, from armHeading: CGFloat, to heading: CGFloat) -> [Joint] {
        let steps = 12
        var paw: [Joint] = []
        var point = palm
        for i in stride(from: steps, through: 0, by: -1) {
            let t = CGFloat(i) / CGFloat(steps)
            let eased = t * t * (3 - 2 * t)
            let angle = armHeading + (heading - armHeading) * eased
            paw.append(Joint(point: point, angle: angle, distance: -t * pawLength))
            let step = pawLength / CGFloat(steps)
            point.x -= sin(angle) * step
            point.y -= cos(angle) * step
        }
        return paw.reversed()
    }

    private mutating func join(_ root: CGPoint, _ c1: CGPoint, _ c2: CGPoint, to paw: [Joint]) {
        let wrist = paw[0].point, samples = 44
        for i in 0..<samples {
            let t = CGFloat(i) / CGFloat(samples), u = 1 - t
            let point = CGPoint(
                x: u*u*u*root.x + 3*u*u*t*c1.x + 3*u*t*t*c2.x + t*t*t*wrist.x,
                y: u*u*u*root.y + 3*u*u*t*c1.y + 3*u*t*t*c2.y + t*t*t*wrist.y)
            let dx = 3*u*u*(c1.x - root.x) + 6*u*t*(c2.x - c1.x) + 3*t*t*(wrist.x - c2.x)
            let dy = 3*u*u*(c1.y - root.y) + 6*u*t*(c2.y - c1.y) + 3*t*t*(wrist.y - c2.y)
            joints.append(Joint(point: point, angle: atan2(dx, dy), distance: 0))
        }
        var distance: CGFloat = 0
        var next = wrist
        for i in joints.indices.reversed() {
            distance += hypot(next.x - joints[i].point.x, next.y - joints[i].point.y)
            joints[i].distance = distance
            next = joints[i].point
        }
        joints += paw
    }

    /// Slim at the wrist, fuller toward the shoulder and into the palm.
    private func halfWidth(at distance: CGFloat) -> CGFloat {
        if distance >= 0 {
            let t = min(distance / 340, 1)
            return metrics.wrist + metrics.shoulderGain * t * (2 - t)
        }
        // Meets the outline of the palm, so the two shapes blend.
        let t = min(-distance / (Self.pawLength * 0.8), 1)
        return metrics.wrist + metrics.palmGain * t * t * (3 - 2 * t)
    }

    func pawTransform(_ pose: Pose) -> CGAffineTransform {
        let palm = joints[joints.count - 1]
        let grow = 1 + 0.09 * pose.lift
        let squash = max(pose.squash, 0.5)
        return CGAffineTransform(translationX: palm.point.x, y: palm.point.y)
            .rotated(by: -palm.angle)
            .scaledBy(x: grow / squash.squareRoot(), y: grow * squash)
    }

    /// `across` runs from -1 (one side) to 1 (the other).
    private func surface(_ joint: Joint, across: CGFloat) -> CGPoint {
        let half = min(max(halfWidth(at: joint.distance) * across, -joint.room.left), joint.room.right)
        return CGPoint(x: joint.point.x + cos(joint.angle) * half, y: joint.point.y - sin(joint.angle) * half)
    }

    func surface(at distance: CGFloat, across: CGFloat) -> CGPoint {
        // Joints run from the shoulder (largest distance) to the palm (smallest).
        guard let i = joints.indices.dropFirst().first(where: { joints[$0].distance <= distance })
        else { return surface(joints[joints.count - 1], across: across) }
        let a = joints[i - 1], b = joints[i]
        // Folded up, a supple arm can be so short that there is nothing that far up.
        let t = max((a.distance - distance) / max(a.distance - b.distance, 0.001), isSupple ? 0 : -.infinity)
        let p = surface(a, across: across), q = surface(b, across: across)
        return CGPoint(x: p.x + (q.x - p.x) * t, y: p.y + (q.y - p.y) * t)
    }

    /// With `sleeveOnly`, stops just under the cuff so that dark fur can't
    /// fringe a light mitten.
    func outline(sleeveOnly: Bool) -> CGPath {
        let joints = sleeveOnly ? joints.filter { $0.distance > Self.cuff - 9 } : joints
        if isSupple { return brushed(joints) }
        return ribbon(joints.map { surface($0, across: -1) }, joints.map { surface($0, across: 1) })
    }

    /// The way a round brush would paint it, so that a tight elbow is round too.
    private func brushed(_ joints: [Joint], wide: CGFloat = 1, roundFrom: CGFloat = -.infinity) -> CGPath {
        let path = CGMutablePath()
        for (a, b) in zip(joints, joints.dropFirst()) { path.addPiece(surface(a, across: -wide), surface(b, across: -wide), surface(b, across: wide), surface(a, across: wide)) }
        // Anywhere else, the sides are smooth by themselves.
        for joint in joints where joint.distance >= roundFrom && min(joint.room.left, joint.room.right) < halfWidth(at: joint.distance) * wide {
            path.addArc(center: joint.point, radius: halfWidth(at: joint.distance) * wide, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
            path.closeSubpath()
        }
        return path
    }

    /// Cut straight off at both ends, and `grow` wider.
    func section(from: CGFloat, to: CGFloat, by grow: CGFloat) -> CGPath {
        let path = CGMutablePath(), joints = joints.filter { $0.distance <= from && $0.distance >= to }
        func edge(_ joint: Joint, _ side: CGFloat) -> CGPoint {
            let half = min(max((halfWidth(at: joint.distance) + grow) * side, -joint.room.left - grow), joint.room.right + grow)
            return CGPoint(x: joint.point.x + cos(joint.angle) * half, y: joint.point.y - sin(joint.angle) * half)
        }
        for (a, b) in zip(joints, joints.dropFirst()) { path.addPiece(edge(a, -1), edge(b, -1), edge(b, 1), edge(a, 1)) }
        return path
    }

    /// The part of the limb below a softly scalloped cuff.
    func mitten() -> CGPath {
        let path = CGMutablePath()
        // Right on a tight elbow there is no room for scallops.
        let room = joints.first { $0.distance <= Self.cuff }.map { min($0.room.left, $0.room.right, 24) / 24 } ?? 1
        let edge = stride(from: CGFloat(-1), through: 1, by: 0.1).map { across in
            surface(at: Self.cuff + 5 * room * cos(across * .pi * 2), across: across)
        }
        let lower = joints.filter { $0.distance < Self.cuff - 1 }
        if isSupple {
            path.addPath(brushed(lower.filter { $0.distance < 0 }))
            let top = lower.prefix { $0.distance >= 0 } + lower.filter { $0.distance < 0 }.prefix(1)
            for (a, b) in zip(top, top.dropFirst()) { path.addPiece(surface(a, across: -1), surface(b, across: -1), surface(b, across: 1), surface(a, across: 1)) }
            path.addTurning(edge + [surface(lower[0], across: 1), surface(lower[0], across: -1)])
            return path
        }
        path.addLines(between: edge + lower.map { surface($0, across: 1) }
            + lower.reversed().map { surface($0, across: -1) })
        path.closeSubpath()
        return path
    }

    /// How far from the wrist the fluffy cuff of a sleeve is.
    static let trim: CGFloat = 38

    /// A costume's sleeve, a little wider than the arm, and its fluffy cuff.
    func sleeve() -> (cloth: CGPath, trim: CGPath) {
        let arm = joints.filter { $0.distance > 40 }
        let cuff = CGMutablePath()
        cuff.addLines(between: stride(from: CGFloat(-1), through: 1, by: 0.25).map { surface(at: Self.trim, across: $0 * 1.08) })
        return (isSupple ? brushed(arm, wide: 1.16, roundFrom: 62) : ribbon(arm.map { surface($0, across: -1.16) }, arm.map { surface($0, across: 1.16) }),
                cuff.copy(strokingWithWidth: 17, lineCap: .round, lineJoin: .round, miterLimit: 1))
    }

    /// Large blotches, never reaching all the way around.
    func patches() -> [CGPath] {
        let first: CGFloat = 44, spacing: CGFloat = 72, thickness: CGFloat = 27
        let last = (joints.first?.distance ?? 0) - 12
        return stride(from: first, to: last, by: spacing).enumerated().map { i, distance in
            let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1
            let reach: CGFloat = i % 3 == 1 ? 1.05 : 1.3
            var upper: [CGPoint] = [], lower: [CGPoint] = []
            for k in 0...10 {
                let t = sin(CGFloat(k) / 10 * .pi / 2)    // denser toward the rounded tip
                let across = side * (1 - reach * t)
                let half = thickness * max(1 - t * t, 0).squareRoot()
                let sag = distance - 5 * t
                upper.append(surface(at: sag + half, across: across))
                lower.append(surface(at: sag - half, across: across))
            }
            return ribbon(upper, lower)
        }
    }

    private func ribbon(_ a: [CGPoint], _ b: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: a + b.reversed())
        path.closeSubpath()
        return path
    }
}

private extension CGMutablePath {
    /// A polygon that always goes around the same way. Overlapping ones would cancel out otherwise.
    func addTurning(_ points: [CGPoint]) {
        let area = zip(points, points.dropFirst() + points.prefix(1)).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y }
        addLines(between: area < 0 ? points.reversed() : points)
        closeSubpath()
    }

    /// Four corners as two triangles, for where the sides cross.
    func addPiece(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) {
        addTurning([a, b, c])
        addTurning([a, c, d])
    }
}
