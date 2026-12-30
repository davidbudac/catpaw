import CoreGraphics
import simd

/// A ball of yarn on a flat floor, and the thread that runs from it back
/// behind the edge, where the cat has the other end.
struct Yarn {
    static let radius = 26.0
    /// As close to the edge as it gets, outline and all, in or out of a hand.
    static let rim = radius + 4
    /// Room it needs where it comes out.
    static let halfWidth: CGFloat = 56

    /// The part of the screen it can roll in, in the perch's frame.
    let room: CGRect
    private(set) var ball: SIMD2<Double>
    var velocity: SIMD2<Double>
    private(set) var turn = simd_quatd(angle: 0.6, axis: simd_normalize(SIMD3(1, 1, 0.3)))
    private(set) var thread: [SIMD2<Double>]
    /// It starts behind the edge, which only counts as a wall once it is out.
    private var isOut = false
    private var length = 0.0
    private var steps = 0
    /// How far it is out of shape: longer along x than y by the first, and
    /// along the diagonal by the second. The last is how far it is picked up.
    private var soft = SIMD8<Double>.zero, softSpeed = SIMD8<Double>.zero
    var lift: Double { soft[2] }
    /// How large it is and how far out of shape, as far as there is room by the edge.
    var shape: (radius: Double, squash: SIMD2<Double>) {
        let isClear = ball.y >= Self.rim, held = Self.radius * 1.08
        // Across the edge while it lies next to it, along it on the way through.
        let room = isClear ? held + ball.y - Self.rim : max(Double(Self.halfWidth) - 2 - abs(ball.x), Self.radius)
        let radius = min(Self.radius * (1 + 0.08 * lift), room)
        let s = SIMD2(soft[0], soft[1]), most = min(0.26 / max(simd_length(s), 0.26), 1)
        func fits(_ part: Double) -> Bool {
            let s = s * part, size = simd_length(s)
            guard size > 1e-6 else { return true }
            let reach = cosh(2 * size) + sinh(2 * size) / size * (isClear ? -s.x : s.x)
            return radius * reach.squareRoot() <= room
        }
        if fits(most) { return (radius, s * most) }
        var low = 0.0, high = most
        for _ in 0..<10 {
            let middle = (low + high) / 2
            if fits(middle) { low = middle } else { high = middle }
        }
        return (radius, s * low)
    }

    /// The thread comes straight out from under the edge, whichever way it goes from there.
    private static let home = SIMD2(0.0, -14), hole = SIMD2(0.0, 1)
    private static let friction = 2.2

    init(room: CGRect, rollingTo target: SIMD2<Double>) {
        self.room = room
        ball = SIMD2(0, -40)
        velocity = (target - ball) * Self.friction
        thread = Array(repeating: Self.home, count: 36)
    }

    /// Something hit it, along `way`, or it hit something.
    mutating func dent(along way: SIMD2<Double>, _ strength: Double) {
        guard simd_length(way) > 0 else { return }
        let n = simd_normalize(way)
        softSpeed[0] -= strength * (n.x * n.x - n.y * n.y)
        softSpeed[1] -= strength * 2 * n.x * n.y
    }

    /// Soft things swing back into shape, and are drawn out a little by speed.
    mutating func wobble(_ dt: Double, isHeld: Bool) {
        let fast = simd_length(velocity)
        var target = SIMD8<Double>(0, 0, isHeld ? 1 : 0, 0, 0, 0, 0, 0)
        if fast > 1 {
            let n = velocity / fast, long = 0.1 * fast / (fast * fast + 700 * 700).squareRoot()
            (target[0], target[1]) = (long * (n.x * n.x - n.y * n.y), long * 2 * n.x * n.y)
        }
        Spring(response: 0.2, damping: 0.28).step(&soft, &softSpeed, toward: target, agility: SIMD8(1, 1, 0.8, 1, 1, 1, 1, 1), dt: dt)
    }

    /// Sends it so that friction alone stops it at `target`.
    mutating func roll(to target: SIMD2<Double>) { velocity = (target - ball) * Self.friction }

    mutating func step(_ dt: Double, friction: Double = 1) {
        velocity *= exp(-Self.friction * friction * dt)
        move(to: ball + velocity * dt)
        let r = Self.radius
        isOut = isOut || ball.y > Self.rim
        if isOut {
            ball.y = bounce(ball.y, 1, Double(room.minY) + Self.rim, Double(room.maxY) - r)
        } else {
            let slack = Double(Self.halfWidth) - r - 2
            ball.x = min(max(ball.x, -slack), slack)
        }
        ball.x = bounce(ball.x, 0, Double(room.minX) + r, Double(room.maxX) - r)
        follow(isTaut: false)
    }

    /// In someone's hand, or under a paw.
    mutating func carry(to point: SIMD2<Double>, _ dt: Double, isTaut: Bool = false) {
        var point = point
        if isTaut {
            // Home the way it came, however far aside the paw picked it up.
            let slack = Double(Self.halfWidth) - Self.rim + max(point.y - Self.rim, 0) * 2
            point.x = min(max(point.x, -slack), slack)
        }
        velocity = (point - ball) / dt
        move(to: point)
        follow(isTaut: isTaut)
    }

    private mutating func move(to point: SIMD2<Double>) {
        let way = point - ball, distance = simd_length(way)
        ball = point
        guard distance > 1e-6 else { return }
        // Rolls without slipping, about the axis across its path.
        let axis = SIMD3(-way.y, way.x, 0) / distance
        turn = simd_normalize(simd_quatd(angle: distance / Self.radius, axis: axis) * turn)
    }

    private mutating func bounce(_ x: Double, _ i: Int, _ low: Double, _ high: Double) -> Double {
        if x < low || x > high { dent(along: i == 0 ? SIMD2(1, 0) : SIMD2(0, 1), min(abs(velocity[i]) / 60, 14)) }
        if x < low {
            velocity[i] = abs(velocity[i]) * 0.72
            return low
        }
        if x > high {
            velocity[i] = -abs(velocity[i]) * 0.72
            return high
        }
        return x
    }

    /// Thread can be pulled but not pushed: slack stays where it lies.
    private mutating func follow(isTaut: Bool) {
        steps += 1
        guard steps.isMultiple(of: 4) else { return }
        let distance = simd_distance(ball, Self.home), last = thread.count - 1
        length = isTaut ? min(length, distance * 1.01) : max(length, distance * 1.1)
        // Until the ball is out, there is no hole to go through.
        let first = ball.y > Self.hole.y ? 1 : 0
        let rest = length / Double(last)
        // It has some stiffness: corners round themselves off.
        for i in 1..<last { thread[i] += ((thread[i - 1] + thread[i + 1]) / 2 - thread[i]) * 0.06 }
        if isTaut {
            // Hauled in: the loops straighten out.
            for i in 1..<last { thread[i] += (simd_mix(Self.home, ball, SIMD2(repeating: Double(i) / Double(last))) - thread[i]) * 0.2 }
        }
        for _ in 0..<12 {
            thread[0] = Self.home
            if first == 1 { thread[1] = Self.hole }
            thread[last] = ball
            for i in first..<last {
                let gap = thread[i + 1] - thread[i], stretch = simd_length(gap)
                guard stretch > rest else { continue }
                let fix = gap * ((stretch - rest) / stretch / 2)
                if i > first { thread[i] += fix }
                if i + 1 < last { thread[i + 1] -= fix }
            }
        }
    }
}

/// A ball of yarn to throw around. The cat bats at it, reels it in when it
/// has rolled too far, and soon takes it home.
struct YarnPlayer: Visitor {
    private(set) var yarn: Yarn
    private(set) var paw: PawPlayer
    private(set) var time = 0.0
    /// How often the cat hit it.
    private(set) var hits = 0
    /// Of the four colours it comes in.
    let color: Int

    private enum Game { case waiting, batting, resting, reeling, fetching }
    private var game = Game.waiting
    private var sinceGame = 0.0
    private var held: Double?
    private var hand = SIMD2<Double>(repeating: 0)
    private var isAboutToHit = false
    /// Hits left before it sits back for a moment. Cats play in bursts.
    private var energy = 3
    private var grip: SIMD2<Double>?
    private var remainder = 0.0
    private var happenings: [Happening] = []
    private let side: Double
    private var rng: SeededGenerator

    /// When the cat has had enough. Throwing the ball gets it going again, up to a point.
    var playtime = 7.0
    private static let encore = 4.0, longestPlaytime = 16.0
    private static let longestHold = 8.0
    private static let rest = 1.7
    /// Further out than this it would have to stretch.
    private static let interest = 265.0
    /// Far enough from the edge to be picked up and carried straight home.
    private static let clear = 110.0

    init(room: CGRect, toward cursor: CGPoint, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.rng = SeededGenerator(seed: rng.next())
        side = Bool.random(using: &rng) ? 1 : -1
        color = .random(in: 0..<4, using: &rng)
        // Toward you, but well clear of the edge.
        let away = SIMD2(Double(cursor.x), max(Double(cursor.y), 1))
        var target = simd_normalize(away) * min(max(simd_length(away), 150), 230)
        target.y = max(target.y, Self.clear)
        yarn = Yarn(room: room, rollingTo: target)
        paw = PawPlayer(.init(beats: [Beat(hold: 1, aim: .hidden)]), temperament: temperament)
        paw.interrupt(with: Choreography.lurk(side), repeats: true)
    }

    var hasLeft: Bool { paw.isFinished }
    var isFinished: Bool { hasLeft }
    var isPurring: Bool { false }
    var needsWholeScreen: Bool { true }
    var isHeld: Bool { held != nil }

    private var ball: CGPoint { CGPoint(x: yarn.ball.x, y: yarn.ball.y) }

    private func isOnBall(_ point: CGPoint) -> Bool {
        game != .fetching && time < Self.longestPlaytime && yarn.ball.y > 0 && hypot(point.x - ball.x, point.y - ball.y) < Yarn.radius + 12
    }

    func catchesClick(at point: CGPoint) -> Bool { isHeld || isOnBall(point) }

    /// Takes the ball. It can be thrown, too. At some point the cat wants it back.
    mutating func poke(at point: CGPoint) {
        guard !hasLeft, isOnBall(point) else { return }
        held = 0
        hand = SIMD2(point.x, point.y)
        // Fingers.
        yarn.dent(along: SIMD2(1, 0), 5)
    }

    mutating func release() {
        guard isHeld else { return }
        held = nil
        playtime = max(playtime, min(time + Self.encore, Self.longestPlaytime))
        let speed = simd_length(yarn.velocity)
        if speed > 2600 { yarn.velocity *= 2600 / speed }
    }

    mutating func collectHappenings() -> [Happening] {
        defer { happenings = [] }
        return happenings
    }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        remainder += min(max(dt, 0), 0.1)
        while remainder >= PerformancePlayer.timeStep, !hasLeft {
            remainder -= PerformancePlayer.timeStep
            step(PerformancePlayer.timeStep, cursor: SIMD2(cursor.x, cursor.y))
        }
    }

    private mutating func step(_ dt: Double, cursor: SIMD2<Double>) {
        time += dt
        sinceGame += dt
        decide()
        paw.step(dt, cursor: ball)
        roll(dt, cursor: cursor)
        yarn.wobble(dt, isHeld: isHeld)
        if game == .batting { bat() }
    }

    // MARK: The cat

    private mutating func decide() {
        guard game != .fetching else { return }
        let distance = hypot(ball.x, ball.y)
        let isClose = distance < Self.interest && yarn.ball.y >= Yarn.radius && Reach.covers(ball)
        switch game {
        case _ where time > playtime && isClose && !isHeld && (yarn.ball.y >= Self.clear * 0.8 || time > playtime + 4):
            play(.fetching)
            paw.interrupt(with: Choreography.fetch(side))
        case .waiting where isClose && time > 0.5, .reeling where isClose && (distance < 210 || isHeld):
            play(.batting)
            paw.interrupt(with: Choreography.bat(side, using: &rng), repeats: true)
        case .batting where energy <= 0 && sinceGame > 0.4:
            play(.resting)
            energy = Int.random(in: 2...3, using: &rng)
            paw.interrupt(with: Choreography.ambush(side), repeats: true)
        case .resting where sinceGame > Self.rest:
            play(.waiting)
        case .batting where !isClose && sinceGame > 0.4:
            play(.waiting)
            paw.interrupt(with: Choreography.lurk(side), repeats: true)
        // It knows how to get it back.
        case .waiting where !isClose && !isHeld && sinceGame > 1.6 && simd_length(yarn.velocity) < 60:
            play(.reeling)
            paw.interrupt(with: Choreography.reel(side), repeats: true)
        case .reeling where isHeld:
            play(.waiting)
            paw.interrupt(with: Choreography.lurk(side), repeats: true)
        default:
            break
        }
    }

    private mutating func play(_ next: Game) {
        game = next
        sinceGame = 0
        isAboutToHit = false
    }

    private mutating func bat() {
        guard paw.isTapping else {
            isAboutToHit = true
            return
        }
        guard isAboutToHit, !isHeld, paw.body.pose.lift < 0.4,
              hypot(paw.toes.x - ball.x, paw.toes.y - ball.y) < Yarn.radius + 20 else { return }
        isAboutToHit = false
        hits += 1
        energy -= 1
        if hits == 1 { happenings.append(.yarn) }
        // Now and then it doesn't know its own strength.
        let isWild = Double.random(in: 0..<1, using: &rng) < 0.18
        var target = yarn.ball
        for _ in 0..<12 {
            let angle = Double.random(in: -1.05...1.05, using: &rng)
            let distance = Double.random(in: isWild ? 340...460 : 120...245, using: &rng)
            target = SIMD2(sin(angle), cos(angle)) * distance
            target.y = max(target.y, Self.clear)
            if simd_distance(target, yarn.ball) > 100 { break }
        }
        yarn.roll(to: target)
        yarn.dent(along: yarn.velocity, 11)
    }

    // MARK: The ball

    private mutating func roll(_ dt: Double, cursor: SIMD2<Double>) {
        let palm = SIMD2(paw.body.pose.x, paw.body.pose.y)
        if game == .fetching, paw.index >= Choreography.fetchPull {
            // Tucked under the paw, closer and closer.
            let hold = paw.tuck(grip ?? yarn.ball - palm)
            grip = hold
            yarn.carry(to: palm + hold, dt, isTaut: true)
        } else if let seconds = held {
            held = seconds + dt
            // Follows the hand with a little weight, which is also what throws it.
            hand += (cursor - hand) * min(dt * 26, 1)
            let r = Yarn.radius, room = yarn.room
            let low = SIMD2(Double(room.minX) + r, Double(room.minY) + Yarn.rim), high = SIMD2(Double(room.maxX) - r, Double(room.maxY) - r)
            let reachable = simd_clamp(hand, low, simd_max(low, high))
            yarn.carry(to: yarn.ball + (reachable - yarn.ball) * min(dt * 40, 1), dt)
            // A button that never comes up doesn't stop the game.
            if seconds > Self.longestHold { release() }
        } else {
            if game == .reeling, paw.index == Choreography.reelPull {
                let way = SIMD2(0, Self.clear) - yarn.ball, home = way / max(simd_length(way), 1)
                yarn.velocity += (home * 900 - yarn.velocity) * min(dt * 9, 1)
            }
            yarn.step(dt, friction: game == .fetching ? 4 : 1)
        }
    }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        guard !hasLeft else { return [] }
        let tint = YarnArtist.tints[color], shape = yarn.shape
        return [
            Drawing(shapes: YarnArtist.thread(yarn.thread, tint: tint, transform: transform), lift: nil),
            Drawing(shapes: YarnArtist.ball(at: ball, radius: shape.radius, squash: shape.squash, turn: yarn.turn, tint: tint, transform: transform),
                    lift: min(max(0.15 + 0.75 * yarn.lift, 0), 1)),
            paw.drawing(look, in: transform),
        ]
    }
}
