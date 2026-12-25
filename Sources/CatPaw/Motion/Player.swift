import Foundation

/// How far a paw can go, in paw units.
enum Reach {
    static let maximum = 600.0
    static let maximumAngle = 1.1
    /// The arm pivots this far behind the edge.
    static let shoulderDepth = 34.0
    /// Distance from the palm's centre to the middle of the toes.
    static let toes = 30.0

    /// Closest place the palm can go so that the toes land on `point`.
    static func palm(touching point: CGPoint) -> CGPoint {
        let dy = max(point.y + shoulderDepth, 1)
        let angle = min(max(atan2(point.x, dy), -maximumAngle), maximumAngle)
        let distance = hypot(point.x, dy) - toes
        let length = min(max(distance, shoulderDepth + 6), maximum)
        return CGPoint(x: sin(angle) * length, y: cos(angle) * length - shoulderDepth)
    }

    /// Whether the toes can land on `point`, or near enough to look intended.
    static func covers(_ point: CGPoint) -> Bool {
        let palm = palm(touching: point)
        let angle = atan2(palm.x, palm.y + shoulderDepth)
        return hypot(palm.x + sin(angle) * toes - point.x, palm.y + cos(angle) * toes - point.y) < 45
    }
}

/// Plays one paw's beats through the spring simulation.
struct PawPlayer {
    private(set) var body = SpringPose(.hidden)
    private(set) var isFinished = false
    let shoulder: Double

    private var beats: [Beat]
    private var index = 0
    private var elapsed = 0.0
    private let temperament: Temperament

    init(_ part: Performance.Part, temperament: Temperament) {
        shoulder = part.shoulder
        beats = part.beats
        self.temperament = temperament
        isFinished = beats.isEmpty
    }

    /// The pose to draw, including the stretch and drag that speed adds.
    var pose: Pose {
        var pose = body.pose
        let velocity = body.velocity
        let length = max(hypot(pose.x, pose.y + Reach.shoulderDepth), 40)
        let along = (velocity[0] * pose.x + velocity[1] * (pose.y + Reach.shoulderDepth)) / length
        let across = (velocity[0] * (pose.y + Reach.shoulderDepth) - velocity[1] * pose.x) / length
        pose.squash += min(max(abs(along) / 9000 * temperament.elasticity, 0), 0.16)
        pose.wrist -= min(max(across / 2600, -0.3), 0.3)
        return pose
    }

    /// `cursor` is in this perch's local frame, in paw units.
    mutating func step(_ dt: Double, cursor: CGPoint) {
        guard !isFinished else { return }
        elapsed += dt
        while index < beats.count - 1, elapsed >= beats[index].hold * temperament.pace {
            elapsed -= beats[index].hold * temperament.pace
            index += 1
        }
        let beat = beats[index]
        body.step(toward: target(for: beat, cursor: cursor), spring: temperament.tune(beat.spring), dt: dt)

        // The last beat always leaves; done as soon as nothing shows.
        if index == beats.count - 1, body.pose.y < Pose.hiddenDepth { isFinished = true }
    }

    /// Drops whatever it was doing and bolts, keeping its momentum.
    mutating func flinch() {
        guard index < beats.count - 1 else { return }
        beats = Choreography.flinch
        index = 0
        elapsed = 0
    }

    private func target(for beat: Beat, cursor: CGPoint) -> Pose {
        var pose = Pose(wrist: beat.wrist, bow: beat.bow, splay: beat.splay,
                        squash: beat.squash, lift: beat.lift)
        switch beat.aim {
        case .hidden:
            pose.x = 0
            pose.y = -110
        case let .edge(x, depth):
            pose.x = x
            pose.y = depth
        case let .cursor(closeness, side, short):
            let palm = Reach.palm(touching: CGPoint(x: cursor.x - shoulder, y: cursor.y))
            let length = hypot(palm.x, palm.y + Reach.shoulderDepth)
            let direction = CGVector(dx: palm.x / length, dy: (palm.y + Reach.shoulderDepth) / length)
            let near = 30.0
            pose.x = palm.x * closeness - direction.dx * short + direction.dy * side
            pose.y = near + (palm.y - near) * closeness - direction.dy * short - direction.dx * side
        }
        return pose
    }
}

/// Runs a whole performance at a fixed time step, so the motion is identical
/// at any refresh rate.
struct PerformancePlayer {
    let move: Move
    private(set) var paws: [PawPlayer]
    private(set) var time = 0.0
    private var remainder = 0.0

    static let timeStep = 1.0 / 480

    init(_ performance: Performance, temperament: Temperament) {
        move = performance.move
        paws = performance.parts.map { PawPlayer($0, temperament: temperament) }
    }

    var isFinished: Bool { paws.allSatisfy(\.isFinished) }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        remainder += min(max(dt, 0), 0.1)   // don't fast-forward after a stall
        while remainder >= Self.timeStep {
            remainder -= Self.timeStep
            time += Self.timeStep
            for i in paws.indices { paws[i].step(Self.timeStep, cursor: cursor) }
        }
    }

    mutating func flinch() {
        for i in paws.indices { paws[i].flinch() }
    }

    /// Whether `point` (local, paw units) is on a visible paw.
    func isTouching(_ point: CGPoint) -> Bool {
        paws.contains { paw in
            !paw.isFinished && paw.body.pose.y > -30
                && hypot(point.x - paw.shoulder - paw.body.pose.x, point.y - paw.body.pose.y) < 52
        }
    }
}
