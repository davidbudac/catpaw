import CoreGraphics

/// The arm of a cat that washes its face. It comes out from under the chin,
/// and back up around an elbow. In the head's upright frame, y down, as if for
/// the right cheek.
struct WashArm: Equatable {
    var channels: SIMD8<Double>

    /// `heading` is where the toes point and `arm` where the wrist comes from: 0 is down, a quarter turn is out,
    /// and a half is up. `back` is how far that carries on before the elbow, which is only out with a `swing` of 1.
    init(palm: CGPoint, heading: Double, arm: Double, back: Double, swing: Double = 1) {
        channels = SIMD8(palm.x, palm.y, heading, arm, back, swing, 0, 0)
    }

    var palm: CGPoint { CGPoint(x: channels[0], y: channels[1]) }

    /// A paw this close to its own face would hide too much of it.
    private static let size = 0.84
    private static let root = CGPoint(x: 6, y: 36)
    var elbow: CGPoint { CGPoint(x: Self.root.x + 62 * channels[5], y: Self.root.y + 68 * channels[5]) }

    /// All of it; again what is in front of the head, from where the arm is furthest from that; and the outline of the paw.
    func drawings(side: Double, _ look: Look, head: CGAffineTransform) -> (all: [PawShape], front: [Drawing], paw: PawShape?) {
        func place(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * side / Self.size, y: p.y / Self.size) }
        let metrics = look.coat == .tiger ? TigerArtist.paw : look.style.metrics
        let limb = Limb(root: place(Self.root), out: place(elbow), palm: place(palm), heading: channels[2] * side, armHeading: channels[3] * side, back: channels[4], metrics: metrics)
        let transform = CGAffineTransform(scaleX: Self.size, y: Self.size).concatenating(head)
        let pose = Pose(splay: -0.6), curl = 0.8
        let all = PawArtist.shapes(for: pose, coat: look.coat, style: look.style, costume: look.costume, palmDown: true, curl: curl, limb: limb, transform: transform)

        func clearance(_ joint: Limb.Joint) -> CGFloat { hypot(joint.point.x * Self.size / 80, (joint.point.y * Self.size - 2) / 62) }
        guard let bend = limb.joints.filter({ $0.distance > 26 }).max(by: { clearance($0) < clearance($1) }) else { return (all, [Drawing(shapes: all, lift: nil)], nil) }
        func paw(isWhole: Bool) -> CGPath {
            let path = CGMutablePath()
            path.addPath(PawArtist.silhouette(for: pose, limb: limb, curl: curl, coat: look.coat, style: look.style, isWhole: isWhole), transform: transform)
            return path
        }
        func arm(from start: CGFloat, to end: CGFloat, by grow: CGFloat) -> CGPath {
            let path = CGMutablePath()
            path.addPath(limb.section(from: start, to: end, by: grow), transform: transform)
            return path
        }
        // A sleeve is wider than the arm. It can be under the paw, never on it. Its cuff is all in front, and
        // the cloth starts further back than the fur, which would show along the edge.
        let isDressed = look.costume == .santa && look.coat != .tiger
        let bare = isDressed ? all.filter { !(PawArtist.clothTints + PawArtist.trimTints).contains($0.tint) } : all
        func worn(_ tints: [Tint], clip: CGPath? = nil) -> Drawing { Drawing(shapes: all.filter { tints.contains($0.tint) }, lift: nil, clip: clip) }
        var sleeve = isDressed ? PawArtist.trimTints.map { worn([$0]) } : []
        let cloth = arm(from: bend.distance + 8, to: Limb.trim, by: 7)
        if isDressed, !cloth.isEmpty { sleeve.insert(worn(PawArtist.clothTints, clip: cloth), at: 1) }
        let front = [Drawing(shapes: bare, lift: nil, clip: arm(from: bend.distance, to: -30, by: 2))] + sleeve + [Drawing(shapes: bare, lift: nil, clip: paw(isWhole: true))]
        return (all, front, PawShape(path: paw(isWhole: false), tint: look.coat.palette.fur))
    }
}
