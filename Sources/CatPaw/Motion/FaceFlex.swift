import CoreGraphics

/// What a head does without meaning to. It turns after its eyes, the ears and
/// whiskers stay behind and swing, a cheek gives way to a hand.
///
/// It only follows: `FacePose` never depends on it, so nothing that aims at the
/// head has to know.
struct FaceFlex {
    /// Where the face points, from -1 to 1 each way; +y looks down the screen.
    var turn = CGPoint.zero
    /// A hand on the right cheek is 1, on the left one -1.
    var press = 0.0
    /// 0 is an ordinary mouth, 1 a broad smile.
    var smile = 0.0
    /// Whether shut eyes curve up, which is content, or down.
    var content = 0.0
    /// How far the ears bend outward, in radians.
    var ears = (left: 0.0, right: 0.0)
    /// How far the whiskers trail: clockwise around the head, and up the face.
    var whiskers = CGPoint.zero
    /// How far the cheeks trail up the face.
    var cheeks = 0.0
    /// Below 0 the nose is squashed, above it is sniffing.
    var nose = 0.0
    /// How far the fur stands on end; 1 is all of it.
    var fluff = 0.0
    /// From -1 to 1.
    var breath = 0.0

    // MARK: Springs

    /// Turn x and y, press, smile, content: follow, and stop where they should.
    private var slow = SIMD8<Double>.zero, slowSpeed = SIMD8<Double>.zero
    /// Left ear, right ear, whiskers x and y, cheeks, nose, fluff: swing past it and back.
    private var loose = SIMD8<Double>.zero, looseSpeed = SIMD8<Double>.zero

    private static let slowly = SIMD8<Double>(1.45, 1.45, 2.4, 2.8, 6, 1, 1, 1)
    private static let loosely = SIMD8<Double>(3.1, 3.1, 3.7, 3.7, 2.6, 5.5, 4.6, 1)

    // MARK: Habits

    private var time = 0.0
    private var rng: SeededGenerator
    private var nextFlick = Double.infinity, nextSniff = Double.infinity
    private var flicks: [(time: Double, ear: Int, strength: Double)] = []

    /// Without a seed it has no habits, and doesn't move by itself.
    init() { rng = SeededGenerator(seed: 0) }

    init(seed: UInt64) {
        rng = SeededGenerator(seed: seed)
        nextFlick = .random(in: 1.3...2.4, using: &rng)
        nextSniff = .random(in: 2.2...3.6, using: &rng)
        isBreathing = true
    }

    private var isBreathing = false

    /// It still follows, but does nothing by itself any more.
    mutating func keepStill() {
        (nextFlick, nextSniff, isBreathing) = (.infinity, .infinity, false)
        breath = 0
    }

    /// A finger on the nose.
    mutating func boop() {
        looseSpeed[5] = -42
        // No sniffing now.
        nextSniff = max(nextSniff, time + 2)
    }

    // MARK: Moving

    /// - Parameters:
    ///   - speed: of the head across its own upright frame, in units a second.
    ///   - spin: in radians a second, clockwise.
    ///   - fluff: how far the fur should stand on end.
    ///   - fold: how far something pushes each ear down, in radians.
    mutating func step(_ dt: Double, gaze: CGPoint, press: Double, isContent: Bool, speed: CGPoint, spin: Double, fluff: Double = 0, fold: (left: Double, right: Double) = (0, 0), isIdle: Bool) {
        time += dt
        let mood = isContent ? 1.0 : 0
        Spring(response: 1, damping: 1).step(&slow, &slowSpeed, toward: SIMD8(gaze.x, gaze.y, press, mood, mood, 0, 0, 0), agility: Self.slowly, dt: dt)

        // Drag, which has its limits.
        let aside = soft(spin / 1.2 + speed.x / 420), down = soft(speed.y / 420)
        func ear(_ side: Double) -> Double {
            let bend = -side * aside * 0.42 - down * 0.5
            // There is no room beside a notch.
            return bend > 0 ? bend * 0.4 : bend
        }
        // On the way out, cheeks that hang behind would be the last to go.
        let target = SIMD8(ear(-1) + fold.left, ear(1) + fold.right, -0.26 * aside, down, down < 0 ? down * 0.4 : down, 0, fluff, 0)
        habits(isIdle: isIdle)
        Spring(response: 1, damping: 0.36).step(&loose, &looseSpeed, toward: target, agility: Self.loosely, dt: dt)

        turn = CGPoint(x: slow[0], y: slow[1])
        (self.press, smile, content) = (slow[2], slow[3], min(max(slow[4], 0), 1))
        ears = (loose[0], loose[1])
        whiskers = CGPoint(x: loose[2], y: loose[3])
        cheeks = loose[4]
        nose = loose[5]
        self.fluff = max(loose[6], 0)
        if isBreathing { breath = sin(time * 2 * .pi / 3.2) }
    }

    private func soft(_ x: Double) -> Double { x / (1 + x * x).squareRoot() }

    /// An ear flicks, once or twice, and the nose goes.
    private mutating func habits(isIdle: Bool) {
        if time >= nextFlick {
            nextFlick = time + .random(in: 2.2...5, using: &rng)
            let ear = Bool.random(using: &rng) ? 1 : 0, isDouble = Bool.random(using: &rng)
            if isIdle { flicks = [(time, ear, 1)] + (isDouble ? [(time + 0.19, ear, 0.8)] : []) }
        }
        if let flick = flicks.first, time >= flick.time {
            flicks.removeFirst()
            looseSpeed[flick.ear] += 11.5 * flick.strength
        }
        if time >= nextSniff {
            if isIdle, time < nextSniff + 0.54 {
                // Three times, a little up and wide.
                loose[5] = max(sin((time - nextSniff) / 0.18 * 2 * .pi), 0)
                looseSpeed[5] = 0
            } else {
                nextSniff = time + .random(in: 3...6, using: &rng)
            }
        }
    }
}
