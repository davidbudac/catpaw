import CoreGraphics
import Foundation

/// Finds a toy mouse, hooks a paw around it and draws it in under itself:
/// under its chin if the face is out, and under the edge if it isn't.
struct TuckPlayer: Visitor {
    /// Where the arm wants to be next.
    private struct Step {
        /// What `at` is measured from. `head` moves along with the face, behind
        /// it. On the way home it is the toy that is aimed, not the palm.
        enum Frame { case edge, head, toy, halfway, home }
        var hold: Double
        var frame: Frame
        /// With +x away from the middle.
        var at = CGPoint.zero
        /// How far the arm bends around the toy, in radians; negative is inward.
        var fold: Double
        var bow: Double
        var splay = 0.0
        var squash = 1.0
        var lift = 0.05
        var spring = Spring.easy
    }

    let edge: Edge
    private(set) var face: FacePlayer?
    private(set) var time = 0.0
    /// The middle of the toy.
    private(set) var spot: CGPoint
    /// Seconds since it let go of the toy for good.
    private(set) var dropped: Double?
    private(set) var body = SpringPose(.hidden)
    private(set) var hasLeft = false
    private var flex = PawFlex(), mouse = ToyFlex(Gift.mouse.end)

    private let steps: [Step]
    private let side: Double
    private let shoulder: Double
    /// Where the toy lay, and where it goes.
    private let start: CGPoint, home: CGPoint
    private let temperament: Temperament
    private var index = 0
    private var elapsed = 0.0
    private var fold = 0.0
    private var foldSpeed = 0.0
    /// How far the toes have closed.
    private var curl = 0.0
    private var remainder = 0.0

    /// The step on which the paw has closed around it.
    private static let grab = 4
    private static let fade = 0.5

    /// Only from above is there a chin with room under it.
    init(edge: Edge, toward cursor: CGPoint, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.init(edge: edge, toward: cursor, showsFace: edge == .top && Bool.random(using: &rng), temperament: temperament, using: &rng)
    }

    init(edge: Edge, toward cursor: CGPoint, showsFace: Bool, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.edge = edge
        self.temperament = temperament
        side = cursor.x < 0 ? -1 : 1
        if showsFace {
            // Short legs: it only bothers with what lies right under its chin.
            start = CGPoint(x: 56 * side, y: 172)
            home = CGPoint(x: 4 * side, y: 134)
            shoulder = 26 * side
            face = FacePlayer(.tucking, edge: edge, side: side, temperament: temperament, using: &rng)
            steps = Self.underChin
        } else {
            // Off to one side, so that the arm stays behind the notch.
            start = CGPoint(x: 48 * side, y: 190)
            home = CGPoint(x: -30 * side, y: -8)
            shoulder = 18 * side
            steps = Self.underEdge
        }
        spot = start
    }

    // MARK: Script

    private static let around = Spring(response: 0.3, damping: 0.85), pull = Spring(response: 0.45, damping: 0.92)
    private static let tug = Spring(response: 0.5, damping: 0.9), settle = Spring(response: 0.6, damping: 0.95)

    private static let underEdge = [
        Step(hold: 0.05, frame: .edge, at: CGPoint(x: 0, y: -110), fold: 0, bow: 0.6, spring: .quick),
        // The paw hangs loosely on its way there.
        Step(hold: 0.42, frame: .toy, at: CGPoint(x: 22, y: -52), fold: 0.35, bow: 1, splay: -0.4, lift: 0.9),
        // Past it on the outside, coming down, and around the back.
        Step(hold: 0.26, frame: .toy, at: CGPoint(x: 52, y: 6), fold: -0.35, bow: 0.8, splay: 0.4, lift: 0.4, spring: around),
        Step(hold: 0.2, frame: .toy, at: CGPoint(x: 26, y: 46), fold: -0.42, bow: 0.2, splay: 0.7, squash: 1.06, spring: .brisk),
        Step(hold: 0.3, frame: .toy, at: CGPoint(x: -12, y: 36), fold: -0.62, bow: 0.22, splay: -0.3, spring: .brisk),
        // One pull, a breath, and another.
        Step(hold: 0.46, frame: .halfway, fold: -0.64, bow: 0.25, splay: -0.6, squash: 0.96, spring: pull),
        Step(hold: 0.22, frame: .halfway, at: CGPoint(x: 4, y: 7), fold: -0.59, bow: 0.25, splay: 0.3),
        Step(hold: 0.55, frame: .home, fold: -0.66, bow: 0.25, splay: -0.7, squash: 0.94, spring: tug),
        // Mine.
        Step(hold: 0.35, frame: .home, at: CGPoint(x: 3, y: 5), fold: -0.59, bow: 0.25, splay: 0.4, spring: settle),
        Step(hold: 0.35, frame: .home, at: CGPoint(x: -3, y: -3), fold: -0.67, bow: 0.25, splay: -0.8, squash: 0.92, spring: settle),
        Step(hold: 1, frame: .edge, at: CGPoint(x: 0, y: -150), fold: -0.56, bow: 0.2, splay: -0.8, squash: 0.92, spring: Spring(response: 0.55, damping: 0.95)),
    ]

    /// The same, in small. `FaceMood.tucking` keeps time with it.
    private static let underChin = [
        Step(hold: 1.1, frame: .head, at: CGPoint(x: 18, y: 18), fold: 0, bow: 0.6, spring: .quick),
        Step(hold: 0.42, frame: .toy, at: CGPoint(x: 26, y: -36), fold: 0.1, bow: 0.4, splay: -0.4, lift: 0.9),
        Step(hold: 0.26, frame: .toy, at: CGPoint(x: 38, y: 0), fold: -0.35, bow: 0.3, splay: 0.4, lift: 0.4, spring: around),
        Step(hold: 0.2, frame: .toy, at: CGPoint(x: 24, y: 22), fold: -0.75, bow: -0.08, splay: 0.7, squash: 1.06, spring: .brisk),
        Step(hold: 0.3, frame: .toy, at: CGPoint(x: 6, y: 26), fold: -0.95, bow: -0.09, splay: -0.3, spring: .brisk),
        Step(hold: 0.46, frame: .halfway, fold: -0.75, bow: -0.1, splay: -0.6, squash: 0.96, spring: pull),
        Step(hold: 0.22, frame: .halfway, at: CGPoint(x: 4, y: 7), fold: -0.65, bow: -0.1, splay: 0.3),
        Step(hold: 0.55, frame: .home, fold: -0.6, bow: -0.1, splay: -0.7, squash: 0.94, spring: tug),
        Step(hold: 0.35, frame: .home, at: CGPoint(x: 3, y: 5), fold: -0.5, bow: -0.1, splay: 0.4, spring: settle),
        Step(hold: 1.05, frame: .home, at: CGPoint(x: -3, y: -3), fold: -0.65, bow: -0.1, splay: -0.8, squash: 0.92, spring: settle),
        // Behind the head before that goes.
        Step(hold: 1, frame: .head, at: CGPoint(x: 8, y: 16), fold: -0.5, bow: -0.08, splay: -0.8, squash: 0.92, spring: Spring(response: 0.34, damping: 0.95)),
    ]

    // MARK: Being touched

    var isFinished: Bool { hasLeft && face?.isFinished ?? true && dropped.map { $0 >= Self.fade } ?? true }
    var isPurring: Bool { face?.isPurring ?? false }
    private var isLeaving: Bool { index == steps.count - 1 }

    func catchesClick(at point: CGPoint) -> Bool { face?.catchesClick(at: point) ?? false }
    mutating func keepStill() { face?.keepStill() }
    mutating func collectHappenings() -> [Happening] { face?.collectHappenings() ?? [] }

    /// Fine, have your mouse.
    mutating func poke(at point: CGPoint) {
        if let face, face.catchesClick(at: point) {
            self.face?.poke(at: point)
        } else if index > 0, !isLeaving, body.pose.y > -30,
                  hypot(point.x - shoulder - body.pose.x, point.y - body.pose.y) < PerformancePlayer.touch {
            face?.startle()
            leave(dropping: true)
        }
    }

    private mutating func leave(dropping: Bool) {
        if dropping { dropped = 0 }
        index = steps.count - 1
        elapsed = 0
    }

    // MARK: Moving

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        remainder += min(max(dt, 0), 0.1)
        while remainder >= PerformancePlayer.timeStep {
            remainder -= PerformancePlayer.timeStep
            step(PerformancePlayer.timeStep, cursor: cursor)
        }
    }

    /// How deep the arm starts: behind the cheek, if there is one.
    private var root: Double? { face.map { $0.pose.depth + 2 } }

    /// How the mouse is turned.
    private var lie: Double { -0.12 * fold * side - edge.angle }

    /// From the palm to whatever is in the bend of the wrist.
    private var crook: CGPoint {
        let pose = body.pose
        let angle = atan2(pose.x, max(pose.y - (root ?? -Reach.shoulderDepth), 70)) * 1.12 + fold * side
        let inner = -side * (face == nil ? 47.0 : 40), ahead = -8.0
        return CGPoint(x: inner * cos(angle) + ahead * sin(angle), y: ahead * cos(angle) - inner * sin(angle))
    }

    private mutating func step(_ dt: Double, cursor: CGPoint) {
        time += dt
        defer { mouse.step(dt, at: spot, angle: lie) }
        dropped = dropped.map { $0 + dt }
        if let before = face?.pose.depth {
            face?.prey = spot
            face?.advance(dt, cursor: cursor)
            // Behind the head, everything goes where the head goes.
            if let face, steps[index].frame == .head {
                body.pose.y += face.pose.depth - before
                if isLeaving, dropped == nil { spot.y += face.pose.depth - before }
            }
        }
        guard !hasLeft else { return }
        if let face, !isLeaving {
            // Petted before it got hold of the thing: what thing?
            if face.isDistracted, index <= Self.grab { leave(dropping: true) }
            else if face.isDistracted, face.beat.depth == .hidden { leave(dropping: false) }
        }

        elapsed += dt
        while !isLeaving, elapsed >= steps[index].hold * temperament.pace {
            elapsed -= steps[index].hold * temperament.pace
            index += 1
        }
        let step = steps[index]
        let origin: CGPoint = switch step.frame {
        case .edge: CGPoint(x: shoulder, y: 0)
        case .head: CGPoint(x: 0, y: face?.pose.depth ?? 0)
        case .toy: start
        case .halfway: CGPoint(x: start.x * 0.55 + home.x * 0.45 - crook.x, y: (start.y + home.y) / 2 - crook.y)
        case .home: CGPoint(x: home.x - crook.x, y: home.y - crook.y)
        }
        let spring = temperament.tune(step.spring)
        body.step(toward: Pose(x: origin.x + step.at.x * side - shoulder, y: origin.y + step.at.y, bow: step.bow * side,
                               splay: step.splay, squash: step.squash, lift: step.lift), spring: spring, dt: dt)
        flex.step(dt, body: body)
        let omega = 2 * .pi / (spring.response * 0.9)
        foldSpeed += ((step.fold - fold) * omega * omega - foldSpeed * omega * 1.8) * dt
        fold += foldSpeed * dt
        curl = min(max(curl + (index >= Self.grab ? dt : -dt) / 0.2, 0), 1)

        if index > Self.grab, dropped == nil {
            // Slides into the bend, and goes where that goes.
            let ease = min(dt * 28, 1)
            spot.x += (shoulder + body.pose.x + crook.x - spot.x) * ease
            spot.y += (body.pose.y + crook.y - spot.y) * ease
        }
        if isLeaving, face?.hasLeft ?? (body.pose.y < -140) { hasLeft = true }
    }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        var drawings: [Drawing] = []
        let opacity = min(time / 0.12, 1) * max(1 - (dropped ?? 0) / Self.fade, 0)
        if opacity > 0, !hasLeft || dropped != nil {
            let place = CGAffineTransform(translationX: spot.x, y: spot.y).rotated(by: lie)
            drawings.append(Drawing(shapes: GiftArtist.shapes(.mouse, flex: mouse, transform: place.concatenating(transform)), lift: 0.1, opacity: opacity))
        }
        if !hasLeft, index > 0 {
            let shapes = PawArtist.shapes(for: body.pose, shoulder: shoulder, coat: look.coat, style: look.style, costume: look.costume,
                                          palmDown: true, curl: curl, fold: fold * side, root: root, flex: flex, transform: transform)
            drawings.append(Drawing(shapes: shapes, lift: body.pose.lift))
        }
        // The chin rests on top of it all.
        return drawings + (face?.drawings(look, in: transform) ?? [])
    }
}
