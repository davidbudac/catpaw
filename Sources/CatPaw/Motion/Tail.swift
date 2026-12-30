import CoreGraphics

/// The other end of the cat. Hangs over the edge and swishes; can be pulled.
struct TailPlayer: Visitor {
    private struct Beat {
        var hold: Double
        var length: Double
        /// How widely it swishes.
        var sway = 0.0
        var curl = 0.0
        var lean = 0.0
        var spring = Spring(response: 0.7, damping: 0.85)
    }

    /// Length, lean, sway, curl.
    private var channels = SIMD8<Double>(repeating: 0)
    private var velocity = SIMD8<Double>(repeating: 0)
    /// What the middle and the end of it make of the curl, each a little later
    /// than what they hang on, and a twitch in the tip.
    private var after = SIMD8<Double>.zero, afterSpeed = SIMD8<Double>.zero
    /// How far the fur stands on end, and how much longer it has reason to.
    private var fur = SIMD8<Double>.zero, furSpeed = SIMD8<Double>.zero
    private var fright = 0.0
    private var habits: SeededGenerator
    private var nextTwitch: Double
    private var isStill = false
    private var beats: [Beat]
    private var index = 0
    private var elapsed = 0.0
    private var remainder = 0.0
    private var phase = 0.0
    private(set) var time = 0.0
    private(set) var hasLeft = false
    private(set) var isPulled = false
    /// Seconds since someone took hold of it, while they still do.
    private var held: Double?
    private var happenings: [Happening] = []
    private let temperament: Temperament

    private static let rootDepth = 36.0
    private static let longestPull = 230.0
    /// Room it needs where it comes out, when pulled as far aside as it goes.
    static let halfWidth: CGFloat = 76

    init(temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.temperament = temperament
        var other = rng
        habits = SeededGenerator(seed: ~other.next())
        nextTwitch = .random(in: 1.4...2.2, using: &habits)
        let s: Double = Bool.random(using: &rng) ? 1 : -1
        beats = [
            Beat(hold: 1.0, length: 150, sway: 0.4, curl: 0.5 * s, spring: Spring(response: 0.9, damping: 0.9)),
            Beat(hold: 1.5, length: 190, sway: 0.7, curl: 0.9 * s),
            Beat(hold: 1.3, length: 185, sway: 0.55, curl: -0.8 * s),
            Beat(hold: 0.35, length: 185, sway: 0.2, curl: 1.7 * s, spring: .brisk),
            Beat(hold: 1.5, length: 190, sway: 0.7, curl: 0.5 * s),
            Beat(hold: 0.6, length: 0, sway: 0.4, curl: 0.6 * s, spring: .lazy),
        ]
    }

    mutating func keepStill() { isStill = true }

    var isFinished: Bool { hasLeft }
    var isPurring: Bool { false }

    /// 0 is sleek, 1 is a bottle brush, and for a moment it can be more than that.
    var puff: Double { fur[0] > 0.02 ? min(fur[0], 1.25) : 0 }

    /// The centreline from the root to the tip, with the heading at each point.
    var spine: [(point: CGPoint, heading: Double)] {
        let count = 40, step = max(channels[0], 0) / Double(count)
        var point = CGPoint(x: 0, y: -Self.rootDepth)
        return (0...count).map { i in
            let s = Double(i) / Double(count)
            let heading = channels[1] + channels[2] * s * sin(phase - 3.2 * s) + curl(at: s) * s * s + after[2] * pow(s, 5)
            defer {
                point.x += sin(heading) * step
                point.y += cos(heading) * step
            }
            return (point, heading)
        }
    }

    private func curl(at s: Double) -> Double {
        s < 0.5 ? channels[3] + (after[0] - channels[3]) * s * 2 : after[0] + (after[1] - after[0]) * (s * 2 - 1)
    }

    private func isTouching(_ point: CGPoint) -> Bool {
        !hasLeft && spine.contains { $0.point.y > -10 && hypot($0.point.x - point.x, $0.point.y - point.y) < 30 }
    }

    func catchesClick(at point: CGPoint) -> Bool { held != nil || isTouching(point) }

    /// Takes hold of the tail. How rude.
    mutating func poke(at point: CGPoint) {
        guard !isPulled, isTouching(point) else { return }
        isPulled = true
        held = 0
        happenings.append(.tailPull)
    }

    mutating func release() {
        guard held != nil else { return }
        held = nil
        beats = [
            Beat(hold: 0.16, length: 150, sway: 0, spring: .quick),
            Beat(hold: 0.4, length: 0, spring: Spring(response: 0.22, damping: 0.9)),
        ]
        index = 0
        elapsed = 0
    }

    /// Whips over to the other side, and swishes there for a while.
    mutating func flick() {
        guard !isPulled, index < beats.count - 1 else { return }
        let s: Double = channels[3] > 0 ? -1 : 1
        fright = 0.35
        beats = [
            Beat(hold: 0.3, length: 175, sway: 0.1, curl: 1.15 * s, spring: .brisk),
            Beat(hold: 4, length: 185, sway: 0.45, curl: 0.8 * s),
            beats[beats.count - 1],
        ]
        index = 0
        elapsed = 0
    }

    /// Has had enough of this.
    mutating func leave() {
        guard !isPulled, index < beats.count - 1 else { return }
        fright = 0.35
        beats = [Beat(hold: 0.4, length: 0, curl: channels[3] * 0.5, spring: .easy)]
        index = 0
        elapsed = 0
    }

    var tip: CGPoint { spine.last!.point }

    mutating func collectHappenings() -> [Happening] {
        defer { happenings = [] }
        return happenings
    }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        remainder += min(max(dt, 0), 0.1)
        while remainder >= PerformancePlayer.timeStep, !hasLeft {
            remainder -= PerformancePlayer.timeStep
            step(PerformancePlayer.timeStep, cursor: cursor)
        }
    }

    private mutating func step(_ dt: Double, cursor: CGPoint) {
        time += dt
        if let seconds = held {
            held = seconds + dt
            // There is a limit, also for a button that never comes up.
            if seconds > 3 { release() }
        } else {
            elapsed += dt
            while index < beats.count - 1, elapsed >= beats[index].hold * temperament.pace {
                elapsed -= beats[index].hold * temperament.pace
                index += 1
            }
        }
        var target: SIMD8<Double>
        var spring = beats[index].spring
        fright -= dt
        var alarm = isPulled ? 1 : fright > 0 ? 0.6 : 0
        if held != nil {
            let dy = max(cursor.y + Self.rootDepth, 1)
            target = SIMD8(min(max(hypot(cursor.x, dy), 70), Self.longestPull), min(max(atan2(cursor.x, dy), -0.8), 0.8), 0, 0, 0, 0, 0, 0)
            spring = Spring(response: 0.14, damping: 0.8)
        } else {
            let beat = beats[index]
            // Somebody is getting close: it thrashes.
            let isBothered = !isPulled && index < beats.count - 1 && spine.contains {
                hypot($0.point.x - cursor.x, $0.point.y - cursor.y) < 60
            }
            target = SIMD8(beat.length, beat.lean, isBothered ? 0.85 : beat.sway, beat.curl, 0, 0, 0, 0)
            phase += dt * (isBothered ? 7 : 3.4)
            if isBothered { alarm = max(alarm, 0.6) }
        }
        // Up at once, and down only when it is quite sure.
        (alarm > fur[0] || furSpeed[0] > 0 ? Spring(response: 0.26, damping: 0.5) : Spring(response: 1.8, damping: 1))
            .step(&fur, &furSpeed, toward: SIMD8(alarm, 0, 0, 0, 0, 0, 0, 0), agility: SIMD8(repeating: 1), dt: dt)
        temperament.tune(spring).step(&channels, &velocity, toward: target, agility: SIMD8(repeating: 1), dt: dt)
        if time >= nextTwitch {
            // The tip has a mind of its own.
            nextTwitch = time + .random(in: 0.7...2.2, using: &habits)
            // Only while the rest hangs quietly.
            if !isPulled, !isStill, index < beats.count - 1, channels[0] > 160, abs(velocity[3]) < 1.5 { afterSpeed[2] += 22 * (Bool.random(using: &habits) ? 1 : -1) }
        }
        Spring(response: 0.24, damping: 0.72).step(&after, &afterSpeed, toward: SIMD8(channels[3], after[0], 0, 0, 0, 0, 0, 0),
                                                   agility: SIMD8(1, 0.9, 1, 1, 1, 1, 1, 1), dt: dt)
        if held == nil, index == beats.count - 1, channels[0] < 14 { hasLeft = true }
    }
}
