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
    static func shapes(for pose: Pose, shoulder: Double = 0, coat: Coat,
                       transform: CGAffineTransform) -> [PawShape] {
        let palette = coat.palette
        let pawTint = palette.mitten ?? palette.fur
        let limb = Limb(pose: pose, shoulder: shoulder)
        var shapes: [PawShape] = []
        func add(_ path: CGPath, _ tint: Tint, _ local: CGAffineTransform = .identity) {
            var full = local.concatenating(transform)
            if let path = path.copy(using: &full) { shapes.append(PawShape(path: path, tint: tint)) }
        }

        add(limb.outline(sleeveOnly: palette.mitten != nil), palette.fur)
        if let stripe = palette.stripe {
            for path in limb.stripes() { add(path, stripe) }
        }
        if let mitten = palette.mitten { add(limb.mitten(), mitten) }

        let splay = CGFloat(min(max(pose.splay, -1.2), 1.3))
        let paw = limb.pawTransform(pose)
        add(palm, pawTint, paw)
        let toes = (0..<4).map { toe($0, splay: splay) }
        for toe in toes { add(ellipse(27, 32), pawTint, toe.concatenating(paw)) }
        for i in 0..<3 { add(crease(between: i, splay: splay), palette.crease, paw) }
        let beanLength = 16.5 + 1.5 * splay
        for toe in toes {
            add(ellipse(12, beanLength), palette.beans,
                CGAffineTransform(translationX: 0, y: 1.5).concatenating(toe).concatenating(paw))
        }
        add(pad, palette.beans, paw)
        return shapes
    }

    // MARK: Paw parts, with the palm's centre at the origin and toes toward +y

    private static func toeAngle(_ i: Int, splay: CGFloat) -> CGFloat {
        [-0.92, -0.31, 0.31, 0.92][i] * (1 + 0.17 * splay)
    }

    private static func toe(_ i: Int, splay: CGFloat) -> CGAffineTransform {
        let angle = toeAngle(i, splay: splay)
        let isMiddle = i == 1 || i == 2
        let distance = (isMiddle ? 33 : 30) + 4.5 * splay
        return CGAffineTransform(translationX: sin(angle) * distance, y: cos(angle) * distance)
            .rotated(by: -angle * 0.72)
    }

    private static func ellipse(_ width: CGFloat, _ height: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: -width / 2, y: -height / 2, width: width, height: height), transform: nil)
    }

    private static let palm: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -31))
        path.addCurve(to: CGPoint(x: 34, y: 6), control1: CGPoint(x: 18, y: -31), control2: CGPoint(x: 32, y: -15))
        path.addCurve(to: CGPoint(x: 0, y: 32), control1: CGPoint(x: 36, y: 24), control2: CGPoint(x: 20, y: 32))
        path.addCurve(to: CGPoint(x: -34, y: 6), control1: CGPoint(x: -20, y: 32), control2: CGPoint(x: -36, y: 24))
        path.addCurve(to: CGPoint(x: 0, y: -31), control1: CGPoint(x: -32, y: -15), control2: CGPoint(x: -18, y: -31))
        path.closeSubpath()
        return path
    }()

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

    private static func crease(between i: Int, splay: CGFloat) -> CGPath {
        let angle = (toeAngle(i, splay: splay) + toeAngle(i + 1, splay: splay)) / 2
        let outer = (i == 1 ? 41.5 : 39.5) + 3 * splay
        let path = CGMutablePath()
        path.move(to: CGPoint(x: sin(angle) * (outer - 11), y: cos(angle) * (outer - 11)))
        path.addLine(to: CGPoint(x: sin(angle) * outer, y: cos(angle) * outer))
        return path.copy(strokingWithWidth: 1.8, lineCap: .round, lineJoin: .round, miterLimit: 1)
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

    private static let pawLength: CGFloat = 40
    /// How far above the wrist a mitten ends.
    private static let cuff: CGFloat = 20

    init(pose: Pose, shoulder: Double) {
        let palm = CGPoint(x: pose.x + shoulder, y: pose.y)
        let root = CGPoint(x: shoulder, y: min(-Reach.shoulderDepth, palm.y - Self.pawLength - 30))
        let swing = atan2(palm.x - root.x, palm.y - root.y)
        let heading = swing * 1.12 + pose.wrist

        // The paw's own centreline curves from the arm's heading into its own.
        let armHeading = swing * 1.12 + pose.wrist * 0.25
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
        let bend = pose.bow * min(70, length * 0.3)
        let normal = CGVector(dx: cos(swing), dy: -sin(swing))
        let c1 = CGPoint(x: root.x + sin(swing * 0.3) * length * 0.4 + normal.dx * bend,
                         y: root.y + cos(swing * 0.3) * length * 0.4 + normal.dy * bend)
        let c2 = CGPoint(x: wrist.x - sin(armHeading) * length * 0.34 + normal.dx * bend * 0.35,
                         y: wrist.y - cos(armHeading) * length * 0.34 + normal.dy * bend * 0.35)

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
    private static func halfWidth(at distance: CGFloat) -> CGFloat {
        if distance >= 0 {
            let t = min(distance / 340, 1)
            return 18.5 + 14 * t * (2 - t)
        }
        // Meets the outline of the palm, so the two shapes blend.
        let t = min(-distance / (pawLength * 0.8), 1)
        return 18.5 + 11 * t * t * (3 - 2 * t)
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
        let half = Self.halfWidth(at: joint.distance) * across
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

    /// Tabby markings wrapped around alternate sides of the arm.
    func stripes() -> [CGPath] {
        let last = (joints.first?.distance ?? 0) - 12
        return stride(from: CGFloat(16), to: last, by: 34).enumerated().map { i, distance in
            let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1
            let reach: CGFloat = i % 3 == 1 ? 1.05 : 1.3
            let thickness: CGFloat = 6.5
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
