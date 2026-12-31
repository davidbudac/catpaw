import CoreGraphics

/// Licks a paw, rolls its head into it and pulls it down over an ear, licks it
/// again, and stops when it sees you looking.
struct WashPlayer: Visitor {
    let edge: Edge
    private(set) var face: FacePlayer
    private(set) var arm: WashArm
    /// The cheek it is working on, in the head's upright frame.
    private let side: Double
    private let temperament: Temperament
    private var speed = SIMD8<Double>.zero
    /// Whether the paw is still, or again, behind the head.
    private(set) var isBehind = true
    private var remainder = 0.0

    init(edge: Edge, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.edge = edge
        self.temperament = temperament
        let either: Double = Bool.random(using: &rng) ? 1 : -1
        // From the side, only one cheek is out here.
        side = switch edge {
        case .top, .bottom: either
        case .left: 1
        case .right: -1
        }
        face = FacePlayer(.washing, edge: edge, side: side, temperament: temperament, using: &rng)
        arm = Self.away
    }

    var time: Double { face.time }
    var isArmAway: Bool {
        isBehind && hypot(arm.palm.x - Self.away.palm.x, arm.palm.y - Self.away.palm.y) < 12
            || max(arm.palm.applying(armTransform).y + 45, arm.elbow.applying(armTransform).y + 22) < 0
    }
    var hasLeft: Bool { face.hasLeft && isArmAway }
    var isFinished: Bool { face.isFinished && hasLeft }
    var isPurring: Bool { face.isPurring }

    /// Touching the paw is as rude as touching the nose.
    mutating func poke(at point: CGPoint) { face.poke(at: isOnArm(point) ? CGPoint(x: 0, y: 20).applying(face.headTransform) : point) }
    func catchesClick(at point: CGPoint) -> Bool { face.catchesClick(at: point) || isOnArm(point) }
    private func isOnArm(_ point: CGPoint) -> Bool {
        let palm = arm.palm.applying(armTransform)
        return !isArmAway && !isBehind && hypot(point.x - palm.x, point.y - palm.y) < 34
    }
    mutating func collectHappenings() -> [Happening] { face.collectHappenings() }
    mutating func keepStill() { face.keepStill() }

    // MARK: Where the arm goes

    private static let up = Double.pi

    /// Folded up behind the head.
    private static let away = WashArm(palm: CGPoint(x: 14, y: -4), heading: -up + 0.3, arm: -up + 0.3, back: 14, swing: 0)
    /// Below the chin, where it can pass from behind the head to the front of it.
    private static let below = WashArm(palm: CGPoint(x: 14, y: 116), heading: -up + 0.45, arm: -up + 1.55, back: 60, swing: 0.55)
    private static let waiting = WashArm(palm: CGPoint(x: 14, y: 100), heading: -up + 0.45, arm: -up + 1.55, back: 66, swing: 0.55)
    /// Right under the mouth.
    private static let licked = WashArm(palm: CGPoint(x: 8, y: 84), heading: -up + 0.54, arm: -up + 1.7, back: 70, swing: 0.5)

    /// Around the outside, and on the ear from behind.
    private static func rising(_ t: Double, back: Double) -> WashArm {
        t < 0.3 ? WashArm(palm: CGPoint(x: 58, y: 56), heading: -up + 0.3, arm: -up + 0.15, back: 34, swing: 0.9) : wiping(0, back: back)
    }

    /// Over the ear, the eye and the cheek, to the mouth.
    private static func wiping(_ t: Double, back: Double) -> WashArm {
        let s = FaceArtist.smooth(t), u = 1 - s, end = s * s * s, from = CGPoint(x: 66 - 5 * back, y: -24 - 14 * back), via = CGPoint(x: 72, y: 34), to = licked.palm
        return WashArm(palm: CGPoint(x: u * u * from.x + 2 * u * s * via.x + s * s * to.x, y: u * u * from.y + 2 * u * s * via.y + s * s * to.y),
                       heading: -up + 0.6 - 0.06 * s + 0.3 * sin(.pi * s), arm: -up + 0.1 + 1.6 * end, back: 34 + 36 * end, swing: 0.9 - 0.4 * end)
    }

    private var isWanted: Bool { !face.isDistracted && face.beat.paw != nil }

    private var target: (WashArm, Spring) {
        let hasFled = face.isDistracted && face.beat.depth == .hidden
        if !hasFled, isBehind == isWanted { return (Self.below, Spring(response: 0.36, damping: 0.95)) }
        guard isWanted, let paw = face.beat.paw else { return (Self.away, hasFled ? .quick : Spring(response: 0.36, damping: 0.95)) }
        switch paw {
        case .waits: return (Self.waiting, .easy)
        case .isLicked:
            // It gives a little.
            var arm = Self.licked
            arm.channels[1] += 0.35 * max(face.bob, 0)
            return (arm, Spring(response: 0.26, damping: 0.95))
        case let .rises(back): return (Self.rising(face.progress, back: back), Spring(response: 0.3, damping: 0.95))
        case let .wipes(back): return (Self.wiping(face.progress, back: back), Spring(response: 0.16, damping: 1))
        }
    }

    /// The head nods at the paw, not with it.
    var armTransform: CGAffineTransform { CGAffineTransform(scaleX: side, y: 1).concatenating(face.restTransform) }

    // MARK: Moving

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        remainder += min(max(dt, 0), 0.1)
        while remainder >= PerformancePlayer.timeStep {
            remainder -= PerformancePlayer.timeStep
            face.touch = touch
            face.advance(PerformancePlayer.timeStep, cursor: cursor)
            let (target, spring) = target
            temperament.tune(spring).step(&arm.channels, &speed, toward: target.channels, agility: SIMD8(repeating: 1), dt: PerformancePlayer.timeStep)
            if arm.palm.y > 101 { isBehind = !isWanted }
        }
    }

    /// What it pushes out of the way: the ear, and then the cheek.
    private var touch: (cheek: Double, ear: Double) {
        guard isWanted, case .wipes = face.beat.paw else { return (0, 0) }
        func near(_ y: Double, _ width: Double) -> Double { exp(-pow((arm.palm.y - y) / width, 2)) }
        return (0.75 * near(44, 26) * side, 0.75 * near(-20, 22) * side)
    }

    // MARK: Drawing

    /// Where the tongue lies on the paw, in the head's upright frame, while it is out.
    private var tongue: CGPoint? {
        guard isWanted, case let .isLicked(strokes) = face.beat.paw else { return nil }
        let t = (face.progress * strokes).truncatingRemainder(dividingBy: 1)
        guard t > 0.2, t < 0.92 else { return nil }
        // It is let go of at the top.
        let hold = 1 - FaceArtist.smooth((t - 0.74) / 0.18), mouth = 34 + 9 * face.flex.turn.y
        let spot = 60 - 3 * FaceArtist.smooth((t - 0.3) / 0.4) - face.bob
        return CGPoint(x: 2 * side, y: mouth + (spot - mouth) * hold)
    }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        let head = face.drawings(look, in: transform)
        guard !isArmAway else { return head }
        let (all, front, paw) = arm.drawings(side: side, look, head: face.restTransform.concatenating(transform))
        if isBehind { return [Drawing(shapes: all, lift: 0.1)] + head }
        let tongue = tongue.map { FaceArtist.tongue(to: $0, width: 21, flex: face.flex, coat: look.coat, transform: face.headTransform.concatenating(transform)) } ?? []
        // Only the paw throws a shadow on the face, or it would show where the arm starts to be in front.
        return [Drawing(shapes: all, lift: 0.1)] + head + (paw.map { [Drawing(shapes: [$0], lift: 0.1)] } ?? []) + front + [Drawing(shapes: tongue, lift: nil)]
    }
}
