import CoreGraphics

/// A filled path. The same list of shapes drives the live layers, the
/// settings previews, the icon and the test renders.
struct PawShape {
    var path: CGPath
    var tint: Tint
}

/// Turns a pose into flat vector shapes, back to front.
///
/// Arm and paw share one centreline, so the wrist bends like a joint and the
/// limb widens into the palm with no seam.
enum PawArtist {
    /// With `palmDown` you see the back of the paw: fur and knuckles, no beans.
    /// `curl` closes the toes over something, up to 1. `fold` bends the arm and the wrist around it, in
    /// radians, and `root` is how deep the arm starts if not behind the edge.
    static func shapes(for pose: Pose, shoulder: Double = 0, coat: Coat, style: PawStyle, costume: Costume? = nil, palmDown: Bool = false, curl: Double = 0,
                       fold: Double = 0, root: Double? = nil, transform: CGAffineTransform) -> [PawShape] {
        let palette = coat.palette
        let pawTint = palette.mitten ?? palette.fur
        let metrics = (coat == .tiger ? TigerArtist.paw : style.metrics)
        let limb = Limb(pose: pose, shoulder: shoulder, fold: fold, root: root, metrics: metrics)
        var shapes: [PawShape] = []
        func add(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity) {
            var full = local.concatenating(transform)
            if let path = path.copy(using: &full) { shapes.append(PawShape(path: path, tint: tint)) }
        }

        add(limb.outline(sleeveOnly: palette.mitten != nil), palette.fur)
        if let stripe = palette.stripe {
            for path in limb.stripes(isTiger: coat == .tiger) { add(path, stripe) }
        }
        if let patches = palette.patches {
            for (i, path) in limb.patches().enumerated() { add(path, i.isMultiple(of: 2) ? patches.warm : patches.dark) }
        }
        if let mitten = palette.mitten { add(limb.mitten(), mitten) }
        if costume == .santa, coat != .tiger {
            let sleeve = limb.sleeve()
            add(sleeve.cloth, Tint(0xD93A3F))
            add(sleeve.trim, Tint(0xFBF8F3))
        }

        // Toes can't be fanned out and closed at once.
        let splay = CGFloat(min(max(pose.splay, -1.2), 1.3 * (1 - curl)))
        let paw = limb.pawTransform(pose)
        let toes = (0..<4).map { toe($0, splay: splay, curl: curl, metrics) }
        if metrics.hasFluff { add(fluff(metrics), pawTint, paw) }
        add(palm(metrics), pawTint, paw)
        // A tiger doesn't bother to put them away.
        let claws = coat == .tiger ? max(pose.claws, 0.8) : pose.claws
        if claws > 0.05 {
            for toe in toes { add(claw(metrics, out: min(claws, 1.1)), Tint(0xEDE6D8), toe.concatenating(paw)) }
        }
        for toe in toes { add(ellipse(metrics.toe), pawTint, toe.concatenating(paw)) }
        if metrics.hasCreases || palmDown {
            // Without beans, they are all that tells the toes apart.
            let length: CGFloat = palmDown ? 14 : 7
            for i in 0..<3 { add(crease(between: i, length: length, splay: splay, metrics), palette.crease, paw) }
        }
        if palmDown { return shapes }

        for (path, local) in beans(splay: splay, metrics) { add(path, palette.beans, local.concatenating(paw)) }

        if metrics.hasShine {
            let shine = palette.beans.lightened(by: 0.62)
            for toe in toes {
                // Light falls on the same side of every bean, however the toe points.
                let center = CGPoint(x: 0, y: metrics.beanShift).applying(toe)
                add(ellipse(CGSize(width: 3.6, height: 5)), shine,
                    CGAffineTransform(translationX: center.x - 2.4, y: center.y - 3.2).rotated(by: 0.5).concatenating(paw))
            }
            add(ellipse(CGSize(width: 5.2, height: 9)), shine,
                CGAffineTransform(translationX: -13.6, y: -12.8).rotated(by: 0.75).concatenating(paw))
        }
        return shapes
    }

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

    private static func toe(_ i: Int, splay: CGFloat, curl: CGFloat = 0, _ m: PawStyle.Metrics) -> CGAffineTransform {
        let angle = toeAngle(i, splay: splay, m)
        let distance = (i == 1 || i == 2 ? m.innerDistance : m.outerDistance) + 4 * splay - 3 * curl
        // Bent toes are seen from above, so they look shorter, and turn inward.
        return CGAffineTransform(translationX: sin(angle) * distance, y: cos(angle) * distance)
            .rotated(by: -angle * (0.72 - 0.75 * curl)).scaledBy(x: 1, y: 1 - 0.14 * curl)
    }

    private static func beans(splay: CGFloat, _ m: PawStyle.Metrics) -> [(CGPath, CGAffineTransform)] {
        let bean = ellipse(CGSize(width: m.bean.width, height: m.bean.height + 1.5 * splay))
        return (0..<4).map { i in
            (bean, CGAffineTransform(translationX: 0, y: m.beanShift).concatenating(toe(i, splay: splay, m)))
        } + [(m.hasHeartPad ? heart : pad,
              CGAffineTransform(translationX: 0, y: m.padShift).scaledBy(x: m.padScale, y: m.padScale))]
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

    private static func crease(between i: Int, length: CGFloat, splay: CGFloat, _ m: PawStyle.Metrics) -> CGPath {
        let angle = (toeAngle(i, splay: splay, m) + toeAngle(i + 1, splay: splay, m)) / 2
        // The gap between toes hardly moves as they spread; stay just inside it.
        let outer: CGFloat = i == 1 ? 38.5 : 37.5
        let path = CGMutablePath()
        path.move(to: CGPoint(x: sin(angle) * (outer - length), y: cos(angle) * (outer - length)))
        path.addLine(to: CGPoint(x: sin(angle) * outer, y: cos(angle) * outer))
        return path.copy(strokingWithWidth: 2.2, lineCap: .round, lineJoin: .round, miterLimit: 1)
    }
}

/// The arm's centreline from shoulder to palm, with a width at every point.
private struct Limb {
    private struct Joint {
        var point: CGPoint
        /// Heading: 0 points along +y, positive turns toward +x.
        var angle: CGFloat
        /// Distance back toward the shoulder from the wrist; negative in the paw.
        var distance: CGFloat
    }

    private var joints: [Joint] = []
    private let metrics: PawStyle.Metrics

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
        let steps = 12
        var paw: [Joint] = []
        var point = palm
        for i in stride(from: steps, through: 0, by: -1) {
            let t = CGFloat(i) / CGFloat(steps)
            let eased = t * t * (3 - 2 * t)
            let angle = armHeading + (heading - armHeading) * eased
            paw.append(Joint(point: point, angle: angle, distance: -t * Self.pawLength))
            let step = Self.pawLength / CGFloat(steps)
            point.x -= sin(angle) * step
            point.y -= cos(angle) * step
        }
        paw.reverse()
        let wrist = paw[0].point

        let length = max(hypot(wrist.x - root.x, wrist.y - root.y), 1)
        let bend = pose.bow * (min(70, length * 0.3) + 18 * folded)
        let out = max(length * 0.4, 62 * folded), back = max(length * 0.34, 78 * folded)
        let normal = CGVector(dx: cos(swing), dy: -sin(swing))
        let c1 = CGPoint(x: root.x + sin(swing * 0.3) * out + normal.dx * bend,
                         y: root.y + cos(swing * 0.3) * out + normal.dy * bend)
        let c2 = CGPoint(x: wrist.x - sin(armHeading) * back + normal.dx * bend * 0.35,
                         y: wrist.y - cos(armHeading) * back + normal.dy * bend * 0.35)

        let samples = 44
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
        let half = halfWidth(at: joint.distance) * across
        return CGPoint(x: joint.point.x + cos(joint.angle) * half, y: joint.point.y - sin(joint.angle) * half)
    }

    private func surface(at distance: CGFloat, across: CGFloat) -> CGPoint {
        // Joints run from the shoulder (largest distance) to the palm (smallest).
        guard let i = joints.indices.dropFirst().first(where: { joints[$0].distance <= distance })
        else { return surface(joints[joints.count - 1], across: across) }
        let a = joints[i - 1], b = joints[i]
        let t = (a.distance - distance) / max(a.distance - b.distance, 0.001)
        let p = surface(a, across: across), q = surface(b, across: across)
        return CGPoint(x: p.x + (q.x - p.x) * t, y: p.y + (q.y - p.y) * t)
    }

    /// With `sleeveOnly`, stops just under the cuff so that dark fur can't
    /// fringe a light mitten.
    func outline(sleeveOnly: Bool) -> CGPath {
        let joints = sleeveOnly ? joints.filter { $0.distance > Self.cuff - 9 } : joints
        return ribbon(joints.map { surface($0, across: -1) }, joints.map { surface($0, across: 1) })
    }

    /// The part of the limb below a softly scalloped cuff.
    func mitten() -> CGPath {
        let path = CGMutablePath()
        let edge = stride(from: CGFloat(-1), through: 1, by: 0.1).map { across in
            surface(at: Self.cuff + 5 * cos(across * .pi * 2), across: across)
        }
        let lower = joints.filter { $0.distance < Self.cuff - 1 }
        path.addLines(between: edge + lower.map { surface($0, across: 1) }
            + lower.reversed().map { surface($0, across: -1) })
        path.closeSubpath()
        return path
    }

    /// A costume's sleeve, a little wider than the arm, and its fluffy cuff.
    func sleeve() -> (cloth: CGPath, trim: CGPath) {
        let arm = joints.filter { $0.distance > 40 }
        let cuff = CGMutablePath()
        cuff.addLines(between: stride(from: CGFloat(-1), through: 1, by: 0.25).map { surface(at: 38, across: $0 * 1.08) })
        return (ribbon(arm.map { surface($0, across: -1.16) }, arm.map { surface($0, across: 1.16) }),
                cuff.copy(strokingWithWidth: 17, lineCap: .round, lineJoin: .round, miterLimit: 1))
    }

    /// Tabby markings wrapped around alternate sides of the arm.
    func stripes(isTiger: Bool) -> [CGPath] { markings(from: isTiger ? 6 : 16, every: isTiger ? 21 : 34, thickness: isTiger ? 6 : 6.5) }

    /// Large blotches, never reaching all the way around.
    func patches() -> [CGPath] { markings(from: 44, every: 72, thickness: 27) }

    private func markings(from first: CGFloat, every spacing: CGFloat, thickness: CGFloat) -> [CGPath] {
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
