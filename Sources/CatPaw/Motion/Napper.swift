import CoreGraphics
import simd

/// The whole cat, on its way to bed in a corner of the screen, asleep there, or on its way out.
///
/// Points are in its own upright frame: the origin on the floor in the middle, y down.
/// Deterministic given a seed.
struct Napper {
    let nap: Nap
    private(set) var time = 0.0

    private(set) var pose = Posture(Nap.sit)
    private var goal = Posture(Nap.sit), speed = Posture([:])
    private var springs = Array(repeating: (rate: 12.0, damping: 0.86), count: Joint.allCases.count)
    private var glides: [Int: Glide] = [:]

    private let story: NapStory
    private var next = 0
    /// Things that came up.
    private var asides: [NapCue] = []
    private var leaving: (since: Double, until: Double)?

    /// What it is doing, breath, weight and habit included; and what follows from that.
    private(set) var posture = Posture(Nap.sit)
    private(set) var bones: Skeleton
    private(set) var feet = Array(repeating: Foot(), count: 4)
    /// From the hips to the tip.
    private(set) var tail: [SIMD3<Double>] = []
    private(set) var face = NapFace()

    private var stroking = Stroking()
    private(set) var isPurring = false
    private var wasPetted = false
    private var pokedAt = -10.0
    private var happenings: [Happening] = []
    private var isStill = false

    init(_ nap: Nap, isShort: Bool = false, seed: UInt64) {
        self.nap = nap
        story = NapStory(nap, isShort: isShort)
        rng = SeededGenerator(seed: seed)
        bones = Skeleton(pose, breathing: 0)
        run()
        posture = breathe(0)
        follow(Self.tick, isFirst: true)
    }

    // MARK: What it is up to

    var isAsleep: Bool { leaving == nil && time >= story.asleep }
    var hasLeft: Bool { leaving.map { time > $0.until } ?? false }
    /// Whether next to nothing moves, so that a few pictures a second will do.
    var isResting: Bool {
        isAsleep && time > story.end && asides.isEmpty && !isPurring && time > pokedAt + 5 && !isTwitching
    }
    /// Whether the floor is its own yet: 0 is before it came or after it left.
    var presence: Double {
        Space.smooth(time / 0.5) * (1 - Space.smooth(leaving.map { (time - $0.until + 0.7) / 0.5 } ?? 0))
    }
    /// Seconds since it landed.
    var sinceLanding: Double { time - story.landing }
    /// Seconds of sleep.
    var slept: Double { isAsleep ? time - story.asleep : 0 }

    /// Straight to how it ends up, for those who would rather nothing moved.
    mutating func keepStill() {
        while time < story.end + 2 { step(Self.tick) }
        isStill = true
        // Not in the middle of a twitch.
        while !isResting { step(Self.tick) }
    }

    private static let tick = 1.0 / 120

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        guard !isStill else { return }
        stroking.feel(cursor, isOver: isAsleep && covers(cursor), dt)
        pet(isAsleep && (isPurring ? stroking.pause < 0.9 : stroking.isPetting))
        var left = min(dt, 0.25)
        while left > 1e-6 {
            step(min(left, Self.tick))
            left -= Self.tick
        }
    }

    /// One eye opens. Not worth getting up for.
    mutating func poke(at point: CGPoint) {
        guard catchesClick(at: point), time > pokedAt + 3.4 else { return }
        pokedAt = time
        let up = nap.pose[.headUp]!, ears = nap.pose[.ears]!
        func aside(_ after: Double, _ way: NapCue.Way, _ pose: [Joint: Double], note: NapCue.Note? = nil) { asides.append(NapCue(time: time + after, pose: pose, way: way, note: note)) }
        aside(0, .brisk, [.rightEye: 0.66, .ears: 1, .rest: 0.3, .headUp: up + 5, .gazeX: 0, .gazeY: 0])
        aside(0.9, .quick, [.gazeX: -0.9])
        aside(1.5, .quick, [.gazeX: 0.4])
        aside(1.9, .lazy, [.rightEye: 0.3])
        aside(2.5, .lazy, [.rightEye: 0, .ears: ears, .headUp: up, .gazeX: 0])
        aside(2.7, .lazy, [.rest: 0.8], note: .sigh)
    }

    /// It likes that, even now.
    private mutating func pet(_ isPetted: Bool) {
        guard isPetted != isPurring else { return }
        isPurring = isPetted
        if isPetted { happenings.append(.petted) }
        let bed = nap.pose
        set([.smile: isPetted ? 1 : 0.1, .ears: isPetted ? -0.1 : bed[.ears]!, .headUp: bed[.headUp]! + (isPetted ? 6 : 0),
             .nod: bed[.nod]! - (isPetted ? 0.35 : 0), .swish: isPetted ? 0.35 : bed[.swish]!], .easy)
    }

    /// Back over the edge. In a hurry it doesn't stretch first.
    mutating func leave(quickly isQuick: Bool = false) {
        guard leaving == nil else { return }
        if isPurring { pet(false) }
        let way = NapStory.leave(at: time, turned: pose[.turn], isQuick: isQuick)
        next = story.cues.count
        glides = [:]
        asides = way.cues
        leaving = (time, way.end)
    }

    mutating func collectHappenings() -> [Happening] {
        defer { happenings = [] }
        return happenings
    }

    // MARK: Where it is

    static let headSize = 74.0

    func covers(_ point: CGPoint) -> Bool {
        let head = Space.flat(bones.head)
        if hypot(point.x - head.x, point.y - head.y) < Self.headSize { return true }
        return stride(from: 0.0, through: 1, by: 0.125).contains { s in
            let p = Space.flat(bones.back(s))
            return hypot(point.x - p.x, point.y - p.y) < bones.radius(s)
        }
    }

    /// Asleep, it is in the way. Before that it isn't there for long enough.
    func catchesClick(at point: CGPoint) -> Bool { !isStill && isAsleep && covers(point) }

    // MARK: Moving

    private struct Glide {
        var from: Double, to: Double, since: Double, over: Double, ease: NapCue.Ease
        func value(at time: Double) -> Double {
            let t = min(max((time - since) / over, 0), 1)
            let eased = switch ease {
            case .inOut: Space.smooth(t)
            case .out: 1 - pow(1 - t, 2.2)
            case .in: t * t
            }
            return from + (to - from) * eased
        }
    }

    private mutating func set(_ targets: [Joint: Double], _ way: NapCue.Way) {
        for (joint, value) in targets {
            let i = joint.rawValue
            goal[i] = value
            if joint.isSwitch {
                pose[i] = value
                continue
            }
            switch way {
            case let .over(seconds, ease): glides[i] = Glide(from: pose[i], to: value, since: time, over: seconds, ease: ease)
            case let .spring(response, damping):
                glides[i] = nil
                springs[i] = (2 * .pi / max(response, 0.05), damping)
                if response < 0.01 { (pose[i], speed[i]) = (value, 0) }
            }
        }
    }

    private mutating func follow(_ cue: NapCue) {
        set(cue.pose, cue.way)
        switch cue.note {
        case .sniff: sniffedAt = time
        case .stretchPaw: stretch = .paw
        case .stretchBoth: stretch = .both
        case .relax: stretch = nil
        case .sigh: sighedAt = time
        case nil: break
        }
    }

    private mutating func run() {
        while next < story.cues.count, story.cues[next].time <= time {
            follow(story.cues[next])
            next += 1
        }
        guard asides.contains(where: { $0.time <= time }) else { return }
        for cue in asides where cue.time <= time { follow(cue) }
        asides.removeAll { $0.time <= time }
    }

    private mutating func step(_ h: Double) {
        time += h
        run()
        for i in 0..<Joint.armsUp.rawValue {
            if let glide = glides[i] {
                let was = pose[i]
                pose[i] = glide.value(at: time)
                speed[i] = (pose[i] - was) / h
                if time >= glide.since + glide.over { glides[i] = nil }
                continue
            }
            let (rate, damping) = springs[i]
            speed[i] += ((goal[i] - pose[i]) * rate * rate - speed[i] * 2 * damping * rate) * h
            pose[i] += speed[i] * h
        }
        posture = breathe(h)
        follow(h)
    }

    // MARK: What nobody decides

    /// Follows, and swings past.
    struct Follower {
        let rate: Double, damping: Double
        var value = 0.0, speed = 0.0

        /// In swings a second.
        init(_ frequency: Double, _ damping: Double) { (rate, self.damping) = (frequency * 2 * .pi, damping) }

        @discardableResult mutating func step(toward target: Double, _ h: Double) -> Double {
            speed += ((target - value) * rate * rate - speed * rate * 2 * damping) * h
            value += speed * h
            return value
        }
    }

    private var turnX = Follower(1.45, 1), turnY = Follower(1.45, 1), sigh = Follower(0.5, 1), jelly = Follower(3.4, 0.24)
    private var ears = [Follower(3.1, 0.36), Follower(3.1, 0.36)]
    private var whiskersX = Follower(3.7, 0.36), whiskersY = Follower(3.7, 0.36), cheeks = Follower(2.6, 0.36), sway = Follower(2.4, 0.36), nose = Follower(5.5, 0.4)
    private var breathing = 0.0, kneading = 0.0, swishing = 0.0
    private var fall = 0.0
    private enum Stretch { case paw, both }
    private var stretch: Stretch?
    private var sniffedAt = -10.0, sighedAt = -10.0
    private var rng: SeededGenerator
    private var nextFlick = 2.0, secondFlick: (time: Double, ear: Int)?
    private var lastHead: (at: SIMD2<Double>, tilt: Double, turn: Double)?

    /// How squashed it still is from landing.
    var wobble: Double { jelly.value }
    private var isTwitching: Bool { ears.contains { abs($0.speed) > 0.35 } || time.truncatingRemainder(dividingBy: Self.tailTwitch) < 1.1 }
    private static let tailTwitch = 5.6, dream = 7.3

    /// The pose, and what breath, weight and habit make of it.
    private mutating func breathe(_ h: Double) -> Posture {
        var q = pose
        // In faster than out.
        breathing += h * q[.pace] * (cos(breathing) > 0 ? 1.25 : 0.85)
        let wave = sin(breathing - 1.2) * q[.breath] / 0.05, sigh = sigh.step(toward: time - sighedAt < 0.75 ? 1 : 0, h)
        q[.belly] *= 1 + 0.11 * sigh
        q[.shoulders] *= 1 + 0.07 * sigh
        q[.headUp] += 1.7 * wave + 5 * sigh
        q[.nod] -= 0.05 * wave
        q[.rest] *= 1 - 0.4 * sigh
        // Landing goes through all of it.
        let fallen = speed[.y], stop = h > 0 && q[.y] > 20 ? min(max(-(fallen - fall) / h / 9000, -1), 1) : 0
        fall = fallen
        let jelly = jelly.step(toward: stop, h)
        q[.flat] *= 1 - 0.13 * jelly
        q[.belly] *= 1 + 0.06 * jelly
        if q[.knead] > 0.01 {
            // The whole shoulder goes into it, and the hips answer.
            kneading += h * 2 * .pi * 1.28
            let a = sin(kneading), k = q[.knead]
            q[.headAside] += a * 7 * k
            q[.tilt] += a * 0.07 * k
            q[.headUp] += (abs(a) - 0.6) * 5 * k
            q[.leftShoulder] += (a > 0 ? 7 : -4) * abs(a) * k
            q[.rightShoulder] += (a < 0 ? 7 : -4) * abs(a) * k
            q[.x] += a * 3.4 * k
            q[.bend] += a * 0.13 * k
            q[.turn] -= a * 0.07 * k
            q[.y] += cos(kneading * 2) * 1.6 * k
        }
        // Weight goes from foot to foot.
        let up = feet.map(\.lift)
        q[.y] += 1.8 * up.max()!
        q[.tilt] += 0.03 * (up[0] - up[1])
        q[.leftShoulder] += 6 * up[0]
        q[.rightShoulder] += 6 * up[1]
        q[.headUp] += 2 * max(up[0], up[1])
        swishing += h * (1.2 + 1.2 * q[.swish])
        return q
    }

    /// Everything that comes after: the head after the eyes, the feet after the body, the tail after the hips.
    private mutating func follow(_ h: Double, isFirst: Bool = false) {
        posture[.look] += 0.15 * turnX.step(toward: posture[.gazeX], h)
        posture[.nod] += 0.3 * turnY.step(toward: posture[.gazeY], h)
        bones = Skeleton(posture, breathing: breathing)
        for i in 0..<4 { walk(i, h, isFirst: isFirst) }
        turnHead(h)
        swing(h, isFirst: isFirst)
    }

    // MARK: Feet

    /// It stays where it is until it has to move.
    struct Foot {
        var at = SIMD3<Double>.zero
        fileprivate var speed = SIMD3<Double>.zero, home = SIMD3<Double>.zero
        fileprivate var stride: (progress: Double, from: SIMD3<Double>)?
        fileprivate var isInAir = false
        fileprivate var spreading = Follower(4.6, 0.38), pressing = Follower(5, 0.38)

        /// How far the toes are apart, how hard they press, and how much they close.
        var splay: Double { min(max(spreading.value, -0.6), 2) }
        var press: Double { min(max(pressing.value, -0.3), 1.4) }
        fileprivate(set) var curl = 0.0
        /// How high it is in a step, from 0 to 1.
        var lift: Double { stride.map { sin(.pi * $0.progress) } ?? 0 }
        var isStepping: Bool { stride != nil }
    }

    private static let stepTime = 0.21

    private mutating func walk(_ i: Int, _ h: Double, isFirst: Bool) {
        let home = bones.home(i), isFront = i < 2
        var foot = feet[i]
        defer { feet[i] = foot }
        if isFirst { (foot.at, foot.home) = (home, home) }
        let drift = (home - foot.home) / h
        foot.home = home

        if isFront, posture[.knead] > 0.2 {
            let a = sin(kneading + (i == 1 ? .pi : 0)), up = max(a, 0)
            let goal = SIMD3(home.x, Nap.pawHeight + 19 * up * posture[.knead], home.z + 5 * up)
            foot.at = Space.mix(foot.at, goal, min(h * 26, 1))
            foot.spreading.step(toward: up > 0.05 ? -0.3 : -1.5 * a, h)
            foot.pressing.step(toward: up > 0 ? 0 : 0.9, h)
            foot.curl += ((up > 0.1 ? 0.9 : 0) - foot.curl) * min(h * 16, 1)
            return
        }
        var lift = 0.0
        if posture[.isLoose] > 0.5 {
            foot.stride = nil
            let rate = (isFront ? 5.2 : 4.4) * 2 * .pi
            foot.speed += ((home - foot.at) * (rate * rate) - foot.speed * (2 * 0.8 * rate)) * h
            foot.at += foot.speed * h
        } else {
            foot.speed = .zero
            let far = hypot(home.x - foot.at.x, home.z - foot.at.z), across = feet[3 - i].stride
            // One of each pair, and the one across from it soon after.
            let patience = across.map { $0.progress < 0.35 ? 7.0 : 15 } ?? 15
            if foot.stride == nil, far > patience, !feet[i ^ 1].isStepping, feet.filter(\.isStepping).count < 2 { foot.stride = (0, foot.at) }
            if let stride = foot.stride {
                let u = min(stride.progress + h / Self.stepTime, 1), e = Space.smooth(u), left = (1 - u) * Self.stepTime + 0.09
                // To where home will be by then, and a little further.
                foot.at = SIMD3(Space.mix(stride.from.x, home.x + drift.x * left, e),
                                Nap.pawHeight + 15 * sin(.pi * u) + (stride.from.y - Nap.pawHeight) * (1 - e),
                                Space.mix(stride.from.z, home.z + drift.z * left, e))
                lift = sin(.pi * u)
                foot.stride = u < 1 ? (u, stride.from) : nil
                if u >= 1 { foot.spreading.speed += 11; foot.pressing.speed += 20 }
            } else {
                foot.at.y += (Nap.pawHeight - foot.at.y) * min(h * 20, 1)
            }
        }
        let isInAir = foot.at.y > Nap.pawHeight + 8
        if posture[.isLoose] > 0.5, foot.isInAir, !isInAir { foot.spreading.speed += 16; foot.pressing.speed += 26 }
        foot.isInAir = isInAir
        let isStretched = stretch == .both && isFront || stretch == .paw && i == 1
        foot.spreading.step(toward: isStretched ? 1.7 + 0.25 * sin(time * 9) : 0, h)
        foot.pressing.step(toward: 0, h)
        foot.curl += ((isInAir || lift > 0.3 ? 0.55 : 0) - foot.curl) * min(h * 14, 1)
    }

    // MARK: Head

    private static func soft(_ x: Double) -> Double { x / (1 + x * x).squareRoot() }

    /// What hangs on it is late.
    private mutating func turnHead(_ h: Double) {
        let q = posture, at = Space.flat(bones.head), turn = bones.chest + q[.look], tilt = q[.tilt], was = lastHead ?? (at, tilt, turn)
        lastHead = (at, tilt, turn)
        let vx = (at.x - was.at.x) / h, vy = (at.y - was.at.y) / h, spin = (tilt - was.tilt) / h, turning = (turn - was.turn) / h
        let across = vx * cos(tilt) + vy * sin(tilt), along = -vx * sin(tilt) + vy * cos(tilt)
        let aside = Self.soft(spin / 1.2 + across / 420 + turning * 0.16), down = Self.soft(along / 420)

        habits()
        for (i, side) in [-1.0, 1].enumerated() {
            let bend = -side * aside * 0.42 - down * 0.5
            ears[i].step(toward: bend > 0 ? bend * 0.4 : bend, h)
        }
        // Sniffs when it has to, and in a dream.
        let sniff = time - sniffedAt < 4 * 0.18 ? max(sin((time - sniffedAt) / 0.18 * 2 * .pi), 0) : 0
        let dreamt = time.truncatingRemainder(dividingBy: Self.dream), dream = isAsleep && dreamt < 0.55 ? 0.7 * max(sin(dreamt / 0.18 * 2 * .pi), 0) : 0

        face.turn = turn
        (face.nod, face.tilt, face.rest) = (q[.nod], tilt, q[.rest])
        (face.gaze, face.pupil) = (CGPoint(x: q[.gazeX], y: q[.gazeY]), q[.pupil])
        (face.leftEye, face.rightEye, face.ears) = (max(q[.leftEye], 0), max(q[.rightEye], 0), q[.ears])
        (face.yawn, face.curl, face.tongue) = (q[.yawn], q[.curl], q[.tongue])
        face.sway = sway.step(toward: -aside, h)
        face.flex.smile = q[.smile]
        face.flex.content = min(max(q[.smile], 0), 1)
        face.flex.ears = (ears[0].value, ears[1].value)
        face.flex.whiskers = CGPoint(x: whiskersX.step(toward: -0.26 * aside, h),
                                     y: whiskersY.step(toward: down + (q[.yawn] > 0.3 ? 0.9 : 0) - 0.2 * q[.rest], h))
        face.flex.cheeks = cheeks.step(toward: down < 0 ? down * 0.4 : down, h)
        face.flex.nose = nose.step(toward: sniff + dream, h)
    }

    /// An ear flicks, once or twice.
    private mutating func habits() {
        let strength = isAsleep ? 0.75 : 1
        if time > nextFlick {
            nextFlick = time + .random(in: 2...5.4, using: &rng)
            let ear = Bool.random(using: &rng) ? 1 : 0
            ears[ear].speed += 11.5 * strength
            if Double.random(in: 0..<1, using: &rng) < 0.45 { secondFlick = (time + 0.19, ear) }
        }
        if let flick = secondFlick, time > flick.time {
            ears[flick.ear].speed += 9 * strength
            secondFlick = nil
        }
    }

    // MARK: Tail

    private static let links = 16
    private var linkTurn = Array(repeating: 0.0, count: links), linkRise = Array(repeating: 0.0, count: links)
    private var linkTurning = Array(repeating: 0.0, count: links), linkRising = Array(repeating: 0.0, count: links)
    private var lastRoot: SIMD3<Double>?, rootSpeed: SIMD3<Double>?
    /// How much the floor holds it up.
    private var isUp = false, floored = 0.0

    /// How thick it is, from the root at 0 to the tip at 1.
    static func tailRadius(_ s: Double) -> Double { 9.5 + 6.5 * sin(min(s * 1.12, 1) * .pi * 0.62) }

    /// Every link hangs on the one before, and is a little later.
    private mutating func swing(_ h: Double, isFirst: Bool) {
        let q = posture, n = Self.links, length = q[.tail] / Double(n)
        var root = bones.spine[0] + Space.ahead(q[.turn] + .pi) * (q[.hips] * 0.72) + Space.up(q[.tailRoot])
        // There is no floor until it is up over the edge, nor when it leaps back down.
        if root.y >= 9 { isUp = true }
        let isFloored = isUp && !(leaving != nil && q[.isLoose] > 0.5)
        floored = min(max(floored + (isFloored ? h : -h) / 0.12, 0), 1)
        root.y += max(9 - root.y, 0) * floored
        let v = lastRoot.map { (root - $0) / h } ?? .zero
        let pull = rootSpeed.map { ((v - $0) / h).clamped(lowerBound: SIMD3(repeating: -9000), upperBound: SIMD3(repeating: 9000)) } ?? .zero
        (lastRoot, rootSpeed) = (root, v)
        let twitching = time.truncatingRemainder(dividingBy: Self.tailTwitch)
        var points = [root]
        for i in 0..<n {
            let s = Double(i) / Double(n - 1)
            let wave = sin(swishing - Double(i) * 0.42) * q[.swish] * (0.3 + s) * 2.6 / Double(n)
            let twitch = isAsleep && i > n - 5 && twitching < 0.9 ? (nap == .roll ? 0.07 : 0.2) * sin(twitching / 0.9 * .pi) : 0
            let turn = (i > 0 ? linkTurn[i - 1] : q[.turn] + .pi + q[.tailTurn]) + q[.tailBend] / Double(n) * (1.6 - 1.2 * s) + wave
            let rise = (i > 0 ? linkRise[i - 1] : q[.tailRise]) + q[.tailArch] / Double(n) + twitch
            if isFirst { (linkTurn[i], linkRise[i]) = (turn, rise) }
            let rate = 2 * .pi * Space.mix(7, 3.4, s), drag = 2 * Space.mix(0.7, 0.42, s) * rate
            let sideways = Space.dot(pull, Space.aside(linkTurn[i])) * 0.012 * s
            linkTurning[i] += ((turn - linkTurn[i]) * rate * rate - linkTurning[i] * drag - sideways) * h
            linkRising[i] += ((rise - linkRise[i]) * rate * rate - linkRising[i] * drag - pull.y * 0.012 * s) * h
            linkTurn[i] += linkTurning[i] * h
            linkRise[i] += linkRising[i] * h
            var p = points[i] + Space.ahead(linkTurn[i], linkRise[i]) * length
            // It lies on the floor, not in it.
            let low = Self.tailRadius(s) * 0.77 + 1.2
            if floored > 0, p.y < low {
                p.y += (low - p.y) * 0.9 * floored
                if linkRising[i] < 0 { linkRising[i] *= 0.8 }
            }
            points.append(p)
        }
        tail = points
    }
}

/// What its face does, whichever way the head is turned.
struct NapFace {
    /// 0 looks at you, and it turns to its left; up to where you only see the back of it.
    var turn = 0.0
    var nod = 0.0, tilt = 0.0
    var gaze = CGPoint.zero, pupil = 1.0
    var leftEye = 1.0, rightEye = 1.0
    var ears = 0.6
    var yawn = 0.0, curl = 0.0, tongue = 0.0
    /// How flat the chin lies on something.
    var rest = 0.0
    /// How far the cheeks stay behind, to the right.
    var sway = 0.0
    /// Smile, ears, whiskers, cheeks and nose.
    var flex = FaceFlex()
}
