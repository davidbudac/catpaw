import Foundation

/// How far a paw can go, in paw units.
enum Reach {
    /// Any longer and it stops looking like a cat's.
    static let maximum = 250.0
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

/// The mark a tap leaves behind.
struct PawPrint: Equatable {
    var pose: Pose
    var shoulder: Double
    var age = 0.0

    private static let fresh = 0.7
    static let fade = 1.3
    static let lifetime = fresh + fade

    var spot: CGPoint { CGPoint(x: pose.x + shoulder, y: pose.y) }
    var opacity: Double { min(max((Self.lifetime - age) / Self.fade, 0), 1) }
}

/// What the claws leave behind, and where the paw was while they did.
struct Scratch: Equatable {
    var poses: [Pose]
    var shoulder: Double
    var age = 0.0

    /// They fade like prints do.
    var opacity: Double { min(max((PawPrint.lifetime - age) / PawPrint.fade, 0), 1) }
}

/// Plays one paw's beats through the spring simulation.
struct PawPlayer {
    private(set) var body = SpringPose(.hidden)
    /// How toes and beans follow. Only for show.
    private(set) var flex = PawFlex()
    private(set) var isFinished = false
    let shoulder: Double

    private var beats: [Beat]
    /// Which beat it is on.
    private(set) var index = 0
    private var elapsed = 0.0
    private let temperament: Temperament
    /// Start over after the last beat instead of leaving.
    private var repeats = false
    /// Stands in for the cursor, for beats aimed at one particular spot.
    private var focus: CGPoint?
    /// Where the paw was when it last lifted off after a tap, until collected.
    private var footprint: Pose?
    /// The marks it is making right now, and the last ones until collected.
    private(set) var scratch: Scratch?
    private var finishedScratch: Scratch?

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

    /// `cursor` is in this perch's local frame, in paw units. A paw told to
    /// stay does everything but leave.
    mutating func step(_ dt: Double, cursor: CGPoint, stay: Bool = false) {
        guard !isFinished else { return }
        elapsed += dt
        while repeats || index < beats.count - 1, elapsed >= beats[index].hold * temperament.pace {
            if stay, isAboutToLeave {
                elapsed = beats[index].hold * temperament.pace
                break
            }
            elapsed -= beats[index].hold * temperament.pace
            let next = (index + 1) % beats.count
            if !beats[next].isTap { liftOff() }
            index = next
        }
        let beat = beats[index]
        body.step(toward: target(for: beat, cursor: focus ?? cursor), spring: temperament.tune(beat.spring), dt: dt)
        flex.step(dt, body: body)

        if beat.isScratch, body.pose.lift < 0.15 {
            // Every few units is enough for a smooth line.
            if let last = scratch?.poses.last {
                if hypot(last.x - body.pose.x, last.y - body.pose.y) > 5 { scratch?.poses.append(body.pose) }
            } else {
                scratch = Scratch(poses: [body.pose], shoulder: shoulder)
            }
        } else if let made = scratch {
            finishedScratch = made
            scratch = nil
        }

        // The last beat always leaves; done as soon as nothing shows.
        if !repeats, index == beats.count - 1, body.pose.y < Pose.hiddenDepth { isFinished = true }
    }

    /// Drops whatever it was doing and bolts, keeping its momentum.
    mutating func flinch() {
        guard repeats || index < beats.count - 1 else { return }
        interrupt(with: Choreography.flinch)
    }

    /// Swaps in new beats, keeping its momentum.
    mutating func interrupt(with beats: [Beat], startingAt index: Int = 0, repeats: Bool = false, focus: CGPoint? = nil) {
        liftOff()
        self.beats = beats
        self.index = index
        self.repeats = repeats
        self.focus = focus
        elapsed = 0
    }

    /// Leaves a print if the paw is touching down right now. It appears from
    /// under the paw, so it is always exactly where the paw was.
    private mutating func liftOff() {
        guard beats[index].isTap, body.pose.lift < 0.3 else { return }
        footprint = body.pose
        footprint?.squash = 1
        footprint?.lift = 0
        footprint?.claws = 0
    }

    mutating func collectPrint() -> PawPrint? {
        defer { footprint = nil }
        return footprint.map { PawPrint(pose: $0, shoulder: shoulder) }
    }

    mutating func collectScratch() -> Scratch? {
        defer { finishedScratch = nil }
        return finishedScratch
    }

    /// Whether it is on its way down onto something, or there already.
    var isTapping: Bool { beats[index].isTap }

    /// Draws what it is dragging home in under the palm as it nears the edge,
    /// so that nothing is left showing when the paw has gone.
    func tuck(_ grip: SIMD2<Double>) -> SIMD2<Double> {
        let length = (grip * grip).sum().squareRoot(), room = 20 + max(body.pose.y + 35, 0) * 0.7
        return length > room ? grip * (room / length) : grip
    }

    /// Where the toes are.
    var toes: CGPoint {
        let angle = atan2(body.pose.x, body.pose.y + Reach.shoulderDepth)
        return CGPoint(x: shoulder + body.pose.x + sin(angle) * Reach.toes, y: body.pose.y + cos(angle) * Reach.toes)
    }

    /// Which way the paw points as drawn: 0 is straight out, positive toward +x.
    var heading: Double {
        let pose = pose
        return atan2(pose.x, max(pose.y + Reach.shoulderDepth, 70)) * 1.12 + pose.wrist
    }

    /// Where a point is as seen by the paw, so that it can swing along with it.
    func grip(on point: CGPoint) -> SIMD2<Double> {
        Self.turn(SIMD2(point.x - shoulder - body.pose.x, point.y - body.pose.y), by: heading)
    }

    /// Where something it holds like that has got to.
    func held(_ grip: SIMD2<Double>) -> CGPoint {
        let reach = Self.turn(grip, by: -heading)
        return CGPoint(x: shoulder + body.pose.x + reach.x, y: body.pose.y + reach.y)
    }

    private static func turn(_ v: SIMD2<Double>, by angle: Double) -> SIMD2<Double> {
        SIMD2(v.x * cos(angle) - v.y * sin(angle), v.x * sin(angle) + v.y * cos(angle))
    }

    var isLeaving: Bool { !repeats && index == beats.count - 1 }

    /// On its last visible beat, with nothing left to do but go.
    var isAboutToLeave: Bool {
        !isFinished && !repeats && index == beats.count - 2 && elapsed >= beats[index].hold * temperament.pace
    }

    /// Which way the elbow currently flares.
    var side: Double { body.pose.bow < 0 ? -1 : 1 }

    /// How far a point is from the palm; infinite when there is no paw to see.
    func distance(to point: CGPoint) -> Double {
        guard !isFinished, body.pose.y > -30 else { return .infinity }
        return hypot(point.x - shoulder - body.pose.x, point.y - body.pose.y)
    }

    private func target(for beat: Beat, cursor: CGPoint) -> Pose {
        var pose = Pose(wrist: beat.wrist, bow: beat.bow, splay: beat.splay,
                        squash: beat.squash, lift: beat.lift, claws: beat.claws)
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
        case let .toward(depth):
            // Wide of this, the arm would show beside the notch.
            pose.x = min(max(cursor.x * 0.4, -52), 52)
            pose.y = depth * min(max(cursor.y / 200, 0.6), 1)
        case .nuzzle:
            // Stays under the hand, and reaches after it a little when it goes.
            pose.x = min(max((cursor.x - shoulder) * 0.35, -18), 18)
            pose.y = min(max(84 + (cursor.y - 84) * 0.6, 62), 150)
        }
        return pose
    }
}

/// Runs a whole performance at a fixed time step, so the motion is identical
/// at any refresh rate.
struct PerformancePlayer {
    let move: Move
    private(set) var paws: [PawPlayer]
    private(set) var prints: [PawPrint] = []
    private(set) var scratches: [Scratch] = []
    private(set) var time = 0.0
    private var remainder = 0.0

    private enum Mood { case playing, basking, upset }
    private var mood = Mood.playing
    private var pokes = 0
    private var stroking = Stroking()
    private var happenings: [Happening] = []
    /// How much longer it will put off leaving for a cursor close by.
    private var patience = Self.fullPatience

    static let timeStep = 1.0 / 480
    private static let fullPatience = 1.5
    private static let pokeLimit = 3

    init(_ performance: Performance, temperament: Temperament) {
        move = performance.move
        paws = performance.parts.map { PawPlayer($0, temperament: temperament) }
    }

    /// The cat is gone, though its marks may still be fading.
    var hasLeft: Bool { paws.allSatisfy(\.isFinished) }
    var isFinished: Bool { hasLeft && prints.isEmpty && scratches.isEmpty }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        let dt = min(max(dt, 0), 0.1)   // don't fast-forward after a stall
        feel(cursor, dt)
        let hasCompany = mood == .playing && move.enjoysCompany && distance(to: cursor) < 140
        remainder += dt
        while remainder >= Self.timeStep {
            remainder -= Self.timeStep
            time += Self.timeStep
            let stay = hasCompany && patience > 0
            if stay, paws.contains(where: \.isAboutToLeave) { patience -= Self.timeStep }
            // Fresh until the paw moves off it, or it would fade unseen.
            for i in prints.indices where distance(to: prints[i].spot) > Self.cover { prints[i].age += Self.timeStep }
            prints.removeAll { $0.age >= PawPrint.lifetime }
            for i in scratches.indices { scratches[i].age += Self.timeStep }
            scratches.removeAll { $0.age >= PawPrint.lifetime }
            for i in paws.indices {
                paws[i].step(Self.timeStep, cursor: cursor, stay: stay)
                if let print = paws[i].collectPrint() { add(print) }
                if let scratch = paws[i].collectScratch() { scratches.append(scratch) }
            }
        }
    }

    /// A paw this close to a print hides most of it.
    private static let cover = 45.0

    /// Prints on top of each other would smear, so a new one replaces any it
    /// covers. The paw is still over them, and nobody sees them go.
    private mutating func add(_ print: PawPrint) {
        prints.removeAll { hypot($0.spot.x - print.spot.x, $0.spot.y - print.spot.y) < Self.cover }
        prints.append(print)
    }

    private mutating func feel(_ cursor: CGPoint, _ dt: Double) {
        guard move.enjoysCompany, mood != .upset else { return }
        stroking.feel(cursor, isOver: distance(to: cursor) < (mood == .basking ? 80 : Self.touch), dt)
        if mood == .playing, stroking.isPetting {
            mood = .basking
            happenings.append(.petted)
            for i in paws.indices {
                // Two paws take turns.
                paws[i].interrupt(with: Choreography.bask(paws[i].side), startingAt: i % 2, repeats: true)
            }
        } else if mood == .basking, stroking.pause > 0.9 {
            calmDown()
            for i in paws.indices { paws[i].interrupt(with: Choreography.contented(paws[i].side)) }
        }
    }

    private mutating func calmDown() {
        mood = .playing
        stroking = Stroking()
        patience = Self.fullPatience
    }

    /// A click at `point` (local, paw units). A waving paw takes it as a high
    /// five, up to a point; any other paw bolts.
    mutating func poke(at point: CGPoint) {
        guard mood != .upset, isTouching(point) else { return }
        guard move.wantsHighFive else { return flinch() }
        pokes += 1
        if pokes >= Self.pokeLimit {
            mood = .upset
            for i in paws.indices { paws[i].interrupt(with: Choreography.swat(paws[i].side), focus: point) }
        } else if !isClapping {
            calmDown()
            clapStarted = time
            happenings.append(.highFive)
            for i in paws.indices { paws[i].interrupt(with: Choreography.highFive(paws[i].side), focus: point) }
        }
    }

    /// So that a double-click is one high five, not one and a half.
    private var clapStarted = -Double.infinity
    private var isClapping: Bool { time - clapStarted < 0.5 }

    var isPurring: Bool { mood == .basking }

    mutating func collectHappenings() -> [Happening] {
        defer { happenings = [] }
        return happenings
    }

    mutating func flinch() {
        mood = .upset
        for i in paws.indices { paws[i].flinch() }
    }

    /// Whether `point` (local, paw units) is on a visible paw.
    func isTouching(_ point: CGPoint) -> Bool {
        distance(to: point) < Self.touch
    }

    /// Whether a click at `point` is meant for the paw alone and must not reach
    /// what is underneath. Other paws would only be in the way.
    func catchesClick(at point: CGPoint) -> Bool {
        move.wantsHighFive && isTouching(point)
    }

    static let touch = 52.0

    private func distance(to point: CGPoint) -> Double {
        paws.map { $0.distance(to: point) }.min() ?? .infinity
    }
}
