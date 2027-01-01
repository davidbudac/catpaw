import CoreGraphics

/// Everything that can move on the face, packed like `Pose`.
struct FacePose: Equatable {
    var channels: SIMD8<Double>

    init(depth: Double = 0, slide: Double = 0, tilt: Double = 0, gaze: CGPoint = .zero, open: Double = 1,
         pupil: Double = 1, ears: Double = 0) {
        channels = SIMD8(depth, slide, tilt, gaze.x, gaze.y, open, pupil, ears)
    }

    /// How far the centre of the head is into the screen.
    var depth: Double { get { channels[0] } set { channels[0] = newValue } }
    /// Offset along the edge.
    var slide: Double { channels[1] }
    /// Radians from upright, clockwise.
    var tilt: Double { channels[2] }
    /// Where the pupils are, from -1 to 1 each way; +y looks down the screen.
    var gaze: CGPoint { CGPoint(x: channels[3], y: channels[4]) }
    /// 0 is shut, 1 is open, more is startled.
    var open: Double { channels[5] }
    /// Size of the pupils: 1 is big and friendly.
    var pupil: Double { channels[6] }
    /// -1 is flat to the sides, 1 is pricked.
    var ears: Double { channels[7] }
}

/// How the face comes out.
enum FaceMood: String, CaseIterable {
    /// Just wants to see what you are doing.
    case curious
    /// Has eaten something nice.
    case happy
    /// Would like to know who did that.
    case grumpy
    /// Thinks it is late.
    case sleepy
    /// Has something in its nose.
    case sneezy
    /// The same, but all of its fur goes off.
    case poofy
    /// Is about to pounce. See `HuntPlayer`.
    case stalking
    /// Has its eyes shut and a paw to lick. See `WashPlayer`.
    case washing
    /// Isn't a cat. Has come to say so.
    case roaring
    /// Is putting something away under its chin. See `TuckPlayer`.
    case tucking
}

struct FaceBeat: Equatable {
    /// `tall` leaves room for a paw under the chin.
    enum Depth { case hidden, shy, full, tall }
    /// What a paw does to the face meanwhile. See `WashPlayer`.
    enum Paw: Equatable { case waits, isLicked(strokes: Double), rises(back: Double), wipes(back: Double) }
    enum Gaze: Equatable { case cursor, at(Double, Double) }

    var hold: Double
    var depth: Depth
    var gaze = Gaze.cursor
    var open = 1.0
    var pupil = 1.0
    var ears = 0.6
    var tilt = 0.0
    /// Shut eyes curve up when content and down when merely blinking.
    var isContent = false
    var showsTongue = false
    /// How far the mouth is open; 1 is a proper yawn.
    var gape = 0.0
    /// The head moves down the screen by this much, or up.
    var nod = 0.0
    /// Shifts its weight from one hind leg to the other.
    var isWiggling = false
    var isSneezing = false
    /// Like a wet dog.
    var isShaking = false
    /// How far the fur stands on end.
    var fluff = 0.0
    var paw: Paw?
    var spring = Spring.easy
}

/// A small heart on its way up.
struct Heart: Equatable {
    /// In the upright frame of the head, relative to its centre when released.
    var start: CGPoint
    var center: CGPoint
    var sway: Double
    var age = 0.0

    static let lifetime = 1.5
    var opacity: Double { min(age / 0.15, (Self.lifetime - age) / 0.6, 1) }
    var offset: CGPoint { CGPoint(x: start.x + 7 * sin(age * 4 + sway), y: start.y - 46 * age) }
}

/// A face that peeks around the edge. The head stays upright whichever edge it
/// comes from, so from below the ears show first, and from above the chin.
struct FacePlayer: Visitor {
    let edge: Edge
    /// Something it would rather look at than the cursor.
    var prey: CGPoint?
    private(set) var pose: FacePose
    /// How the flesh follows. Only for show.
    private(set) var flex: FaceFlex
    private(set) var hearts: [Heart] = []
    /// Seconds since it sneezed.
    private(set) var sneeze: Double?
    /// Whether its fur goes off with it, and where the head was when it did.
    let isPoofy: Bool
    private(set) var poofCenter = CGPoint.zero
    static let wispLifetime = 2.2
    /// Petted, booped or chased away: whatever it was up to is off.
    private(set) var isDistracted = false
    /// How far the mouth is open; 1 is a proper yawn.
    var yawn: Double { jaw[0] }
    private(set) var time = 0.0
    private(set) var hasLeft = false

    private var velocity = SIMD8<Double>(repeating: 0)
    private var jaw = SIMD8<Double>(repeating: 0)
    private var jawVelocity = SIMD8<Double>(repeating: 0)
    private var beats: [FaceBeat]
    private(set) var index = 0
    /// Down into every lick, and up with the tongue.
    private(set) var bob = 0.0
    /// A paw of its own against a cheek and an ear, on the right one if above 0.
    var touch = (cheek: 0.0, ear: 0.0)
    private var elapsed = 0.0
    private var repeats = false
    /// What it does all day, if it lives here. Otherwise it leaves in the end.
    private var routine: [FaceBeat]?
    private var remainder = 0.0
    private let temperament: Temperament
    private var rng: SeededGenerator

    private enum State { case looking, basking, upset }
    private var state = State.looking
    /// Won't be petted, booped or chased off.
    private let isFierce: Bool
    private var hasAnswered = false
    private var stroking = Stroking()
    private var happenings: [Happening] = []
    private var boops = 0
    private var patience = 2.5
    private var nextBlink: Double
    private var nextHeart = 0.0

    private static let boopLimit = 3
    private static let agility = SIMD8<Double>(1, 1, 1, 2.6, 2.6, 4, 2, 1.6)

    init(_ mood: FaceMood, edge: Edge, side: Double? = nil, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.edge = edge
        self.temperament = temperament
        let seed = rng.next()
        self.rng = SeededGenerator(seed: seed)
        flex = FaceFlex(seed: ~seed)
        let either: Double = Bool.random(using: &rng) ? 1 : -1
        beats = Self.beats(mood, side: side ?? either)
        pose = FacePose(depth: Self.depth(.hidden, edge))
        nextBlink = .random(in: 1.6...3, using: &rng)
        // Prey that comes closer is no reason to wait.
        if mood == .stalking || mood == .roaring || mood == .tucking { patience = 0 }
        isFierce = mood == .roaring
        isPoofy = mood == .poofy
    }

    var beat: FaceBeat { beats[index] }
    var isFinished: Bool { hasLeft && hearts.isEmpty && !hasWisps }
    /// Some of its fur is still in the air.
    var hasWisps: Bool { isPoofy && sneeze.map { $0 < Self.wispLifetime } ?? false }
    var isPurring: Bool { state == .basking }
    mutating func keepStill() { flex.keepStill() }

    // MARK: Script

    /// Distances at which nothing, the eyes, or most of the face shows.
    static func depth(_ depth: FaceBeat.Depth, _ edge: Edge) -> Double {
        switch (edge, depth) {
        case (.top, .hidden): -66
        case (.top, .shy): 26
        case (.top, .full): 86
        case (.top, .tall): 86
        case (.bottom, .hidden): -146
        case (.bottom, .shy): 14
        case (.bottom, .full): 42
        case (.bottom, .tall): 78
        case (_, .hidden): -112
        case (_, .shy): 2
        case (_, .full): 50
        case (_, .tall): 56
        }
    }

    private static func beats(_ mood: FaceMood, side s: Double) -> [FaceBeat] {
        let away = FaceBeat(hold: 0.5, depth: .hidden, ears: 0.2, spring: Spring(response: 0.5, damping: 0.95))
        switch mood {
        case .curious:
            return [
                FaceBeat(hold: 0.75, depth: .shy, ears: 0.9, spring: .lazy),
                FaceBeat(hold: 0.5, depth: .shy, gaze: .at(-s, 0.1), ears: 0.7),
                FaceBeat(hold: 0.5, depth: .shy, gaze: .at(s, 0.1), ears: 0.7),
                FaceBeat(hold: 1.7, depth: .full, ears: 1, tilt: 0.12 * s),
                // A slow blink is how a cat says it likes you.
                FaceBeat(hold: 0.55, depth: .full, open: 0, ears: 0.4, tilt: 0.05 * s, spring: .lazy),
                FaceBeat(hold: 1.3, depth: .full, ears: 0.8, tilt: -0.12 * s),
                away,
            ]
        case .happy:
            return [
                FaceBeat(hold: 0.9, depth: .full, open: 0, ears: 0.8, tilt: 0.1 * s, isContent: true, showsTongue: true),
                FaceBeat(hold: 0.7, depth: .full, open: 0, ears: 0.8, tilt: -0.1 * s, isContent: true, showsTongue: true),
                FaceBeat(hold: 1.6, depth: .full, pupil: 1.12, ears: 1, tilt: 0.06 * s, showsTongue: true),
                FaceBeat(hold: 0.55, depth: .full, open: 0, ears: 0.5, isContent: true, spring: .lazy),
                away,
            ]
        case .grumpy:
            return [
                FaceBeat(hold: 1.0, depth: .shy, open: 0.55, pupil: 0.6, ears: -1, spring: .brisk),
                FaceBeat(hold: 1.2, depth: .full, open: 0.42, pupil: 0.55, ears: -1, tilt: 0.05 * s),
                FaceBeat(hold: 0.7, depth: .full, open: 0.24, pupil: 0.5, ears: -1, tilt: 0.05 * s),
                away,
            ]
        case .sleepy:
            let slow = Spring(response: 0.75, damping: 0.95)
            return [
                FaceBeat(hold: 1.2, depth: .full, open: 0.5, ears: 0.3, tilt: 0.04 * s, spring: slow),
                FaceBeat(hold: 0.5, depth: .full, open: 0.3, ears: 0.2, tilt: 0.04 * s, spring: slow),
                FaceBeat(hold: 1.5, depth: .full, open: 0, ears: -0.7, tilt: -0.14 * s, gape: 1, spring: slow),
                FaceBeat(hold: 0.5, depth: .full, open: 0, ears: 0.2, tilt: 0),
                // Did it just fall asleep?
                FaceBeat(hold: 1.0, depth: .full, open: 0.45, ears: 0.4, tilt: 0.06 * s, spring: slow),
                FaceBeat(hold: 0.9, depth: .full, open: 0, ears: 0.1, tilt: 0.2 * s, spring: Spring(response: 1.2, damping: 1)),
                FaceBeat(hold: 0.6, depth: .full, open: 0.6, ears: 0.6, spring: .brisk),
                FaceBeat(hold: 0.6, depth: .hidden, open: 0.3, ears: 0.2, spring: .lazy),
            ]
        case .sneezy:
            return [
                FaceBeat(hold: 0.9, depth: .full, ears: 0.9, tilt: 0.06 * s),
                // Something tickles.
                FaceBeat(hold: 0.4, depth: .full, gaze: .at(0, 1), open: 0.7, ears: 0.4),
                FaceBeat(hold: 0.45, depth: .full, open: 0.3, ears: 0, tilt: -0.05 * s, gape: 0.25, nod: -6),
                FaceBeat(hold: 0.35, depth: .full, gaze: .at(0, 1), open: 0.6, ears: 0.3),
                FaceBeat(hold: 0.6, depth: .full, open: 0, ears: -0.3, tilt: -0.1 * s, gape: 0.45, nod: -11),
                FaceBeat(hold: 0.2, depth: .full, open: 0, ears: -1, tilt: 0.05 * s, nod: 17, isSneezing: true, spring: .quick),
                // Who was that?
                FaceBeat(hold: 1.0, depth: .full, open: 1.2, pupil: 0.6, ears: 1, spring: .brisk),
                FaceBeat(hold: 0.5, depth: .full, open: 0, ears: 0.6, tilt: 0.06 * s, isContent: true, showsTongue: true),
                away,
            ]
        case .poofy:
            return [
                FaceBeat(hold: 0.7, depth: .full, ears: 0.9, tilt: 0.06 * s),
                FaceBeat(hold: 0.35, depth: .full, gaze: .at(0, 1), open: 0.7, ears: 0.4),
                FaceBeat(hold: 0.4, depth: .full, open: 0.3, ears: 0, tilt: -0.05 * s, gape: 0.25, nod: -6),
                // Gone again?
                FaceBeat(hold: 0.45, depth: .full, open: 0.9, ears: 0.6, tilt: 0.03 * s),
                FaceBeat(hold: 0.6, depth: .full, open: 0, ears: -0.4, tilt: -0.12 * s, gape: 0.6, nod: -14),
                FaceBeat(hold: 0.22, depth: .full, open: 0, ears: -1, tilt: 0.06 * s, nod: 20, isSneezing: true, fluff: 1, spring: .quick),
                // What was that?
                FaceBeat(hold: 1.0, depth: .full, gaze: .at(0, 0), open: 1.3, pupil: 0.5, ears: 1, fluff: 1, spring: .brisk),
                // And what is that up there?
                FaceBeat(hold: 0.8, depth: .full, gaze: .at(0.25 * s, -1), open: 1.1, pupil: 0.9, ears: 0.5, tilt: 0.1 * s, fluff: 0.95),
                FaceBeat(hold: 0.6, depth: .full, open: 0, ears: 0, isShaking: true, fluff: 0.6, spring: .quick),
                // Good as new. Nearly.
                FaceBeat(hold: 0.9, depth: .full, open: 0, ears: 0.7, tilt: 0.06 * s, isContent: true, showsTongue: true, fluff: 0.26),
                away,
            ]
        case .stalking:
            return [
                FaceBeat(hold: 0.7, depth: .shy, pupil: 0.8, ears: 1),
                FaceBeat(hold: 0.45, depth: .shy, open: 1.1, pupil: 1.25, ears: -0.2, nod: 3),
                FaceBeat(hold: 0.95, depth: .shy, open: 1.1, pupil: 1.25, ears: -0.2, nod: 3, isWiggling: true, spring: .quick),
                FaceBeat(hold: 0.3, depth: .hidden, open: 1.1, pupil: 1.25, ears: -0.6, spring: Spring(response: 0.3, damping: 0.95)),
            ]
        case .roaring:
            return [
                // Just the eyes, for longer than is comfortable.
                FaceBeat(hold: 1.2, depth: .shy, open: 0.8, pupil: 0.8, ears: 0.2, spring: Spring(response: 0.9, damping: 1)),
                FaceBeat(hold: 0.9, depth: .full, open: 0.9, pupil: 0.7, ears: -0.4, tilt: 0.05 * s, spring: .lazy),
                FaceBeat(hold: 0.3, depth: .full, open: 0.7, pupil: 0.6, ears: -0.7, gape: 0.2, nod: 7),
            ] + roar(s) + [away]
        case .tucking:
            return [
                FaceBeat(hold: 1.2, depth: .full, ears: 0.9, tilt: 0.06 * s, spring: .lazy),
                // Watches its own paw do it.
                FaceBeat(hold: 1.2, depth: .full, open: 0.8, ears: 0.7, tilt: -0.1 * s, nod: 4),
                FaceBeat(hold: 0.7, depth: .full, open: 0.65, ears: 0.5, tilt: -0.05 * s, nod: 1),
                FaceBeat(hold: 0.65, depth: .full, open: 0.55, ears: 0.4, tilt: 0.03 * s, nod: 5),
                // And sits on it.
                FaceBeat(hold: 1.5, depth: .full, open: 0, ears: 0.6, tilt: 0.07 * s, isContent: true, nod: 9, spring: .lazy),
                away,
            ]
        case .washing:
            // It is the head that does the work: down on the paw for every lick, and deep into it for the ear.
            func lick(_ strokes: Double) -> FaceBeat {
                FaceBeat(hold: 0.58 * strokes, depth: .tall, gaze: .at(0.12 * s, 1.15), open: 0, ears: -0.15, tilt: 0.05 * s, paw: .isLicked(strokes: strokes))
            }
            func wipe(back: Double) -> [FaceBeat] {
                [
                    FaceBeat(hold: 0.42, depth: .tall, gaze: .at(0.2 * s, 1.7), open: 0, ears: 0, tilt: (0.42 + 0.1 * back) * s, nod: 9, paw: .rises(back: back)),
                    FaceBeat(hold: 0.6, depth: .tall, gaze: .at(0.35 * s, 1.1), open: 0, ears: 0, tilt: -0.02 * s, nod: 1, paw: .wipes(back: back), spring: Spring(response: 0.75, damping: 0.95)),
                ]
            }
            return [
                FaceBeat(hold: 0.45, depth: .tall, open: 0.9, ears: 0.7),
                FaceBeat(hold: 0.42, depth: .tall, gaze: .at(0.2 * s, 1), open: 0.8, ears: 0.4, tilt: 0.04 * s, paw: .waits),
                lick(2)] + wipe(back: 0) + [lick(1)] + wipe(back: 1) + [
                // Oh. You're looking.
                FaceBeat(hold: 0.95, depth: .tall, open: 1.05, pupil: 1.05, ears: 1, showsTongue: true, paw: .waits, spring: .brisk),
                // It's nothing to be ashamed of.
                FaceBeat(hold: 0.4, depth: .tall, open: 0, ears: 0.6, tilt: 0.05 * s, isContent: true),
                away,
            ]
        }
    }

    private static func roar(_ s: Double) -> [FaceBeat] {
        [
            FaceBeat(hold: 0.75, depth: .full, open: 0.75, pupil: 0.55, ears: -1, tilt: -0.09 * s, gape: 1.25, nod: -9, spring: .quick),
            FaceBeat(hold: 0.65, depth: .full, open: 0.75, pupil: 0.55, ears: -1, tilt: 0.09 * s, gape: 1.25, nod: -5, spring: .brisk),
            FaceBeat(hold: 1.1, depth: .full, open: 0.8, pupil: 0.6, ears: -0.8, tilt: 0.03 * s, gape: 0.15),
        ]
    }

    private static func bask(_ s: Double) -> [FaceBeat] {
        let melt = Spring(response: 0.7, damping: 0.95)
        return [1, -1].map {
            FaceBeat(hold: 0.7, depth: .full, open: 0, ears: 0.1, tilt: 0.16 * s * $0, isContent: true, spring: melt)
        }
    }

    private static func contented(_ s: Double) -> [FaceBeat] {
        [
            FaceBeat(hold: 1.5, depth: .full, pupil: 1.15, ears: 0.9, tilt: 0.1 * s),
            FaceBeat(hold: 0.6, depth: .full, open: 0, ears: 0.4, isContent: true, spring: .lazy),
            FaceBeat(hold: 0.5, depth: .hidden, ears: 0.3, spring: .lazy),
        ]
    }

    /// Goes cross-eyed, scrunches up, looks at you again.
    private static func booped(_ s: Double) -> [FaceBeat] {
        [
            FaceBeat(hold: 0.34, depth: .full, gaze: .at(0, 1), open: 1.15, pupil: 0.8, ears: 0.2, spring: .quick),
            FaceBeat(hold: 0.3, depth: .full, open: 0, ears: -0.4, tilt: 0.08 * s, isContent: true, spring: .quick),
            FaceBeat(hold: 1.5, depth: .full, pupil: 1.1, ears: 1, tilt: 0.14 * s),
            FaceBeat(hold: 0.5, depth: .hidden),
        ]
    }

    private static let startled = [
        FaceBeat(hold: 0.16, depth: .full, open: 1.25, pupil: 0.5, ears: 1, spring: .quick),
        FaceBeat(hold: 0.4, depth: .hidden, open: 1.2, pupil: 0.5, ears: -0.6, spring: Spring(response: 0.24, damping: 0.9)),
    ]

    /// All day long. Mostly it watches you.
    private static func awake(_ s: Double) -> [FaceBeat] {
        [
            FaceBeat(hold: 2.8, depth: .full, ears: 0.9, tilt: 0.07 * s),
            FaceBeat(hold: 0.5, depth: .full, open: 0, ears: 0.5, tilt: 0.03 * s, spring: .lazy),
            FaceBeat(hold: 3.4, depth: .full, ears: 0.9, tilt: -0.08 * s),
            FaceBeat(hold: 0.7, depth: .full, gaze: .at(-s, 0.2), ears: 0.7, tilt: -0.04 * s),
            FaceBeat(hold: 0.7, depth: .full, gaze: .at(s, 0.1), ears: 0.8),
            FaceBeat(hold: 3, depth: .full, pupil: 1.1, ears: 1, tilt: 0.1 * s),
            FaceBeat(hold: 1.1, depth: .full, open: 0, ears: 0.7, tilt: -0.05 * s, isContent: true, showsTongue: true),
        ]
    }

    /// Breathes in, breathes out.
    private static func asleep(_ s: Double) -> [FaceBeat] {
        [(-1.0, 0.16), (-8, 0.12)].map { nod, tilt in
            FaceBeat(hold: 2.1, depth: .full, gaze: .at(0, 0.7), open: 0, ears: 0.1, tilt: tilt * s, nod: nod, spring: Spring(response: 1.7, damping: 1))
        }
    }

    /// One lick: nose down on it, up for as long as the tongue will stretch, and back.
    private static func nodding(_ t: Double) -> Double {
        t < 0.3 ? FaceArtist.smooth(t / 0.3) : t < 0.78 ? 1 - 2 * FaceArtist.smooth((t - 0.34) / 0.36) : FaceArtist.smooth((t - 0.78) / 0.22) - 1
    }

    // MARK: Geometry

    /// From the head's upright frame, y down, into the perch's local frame.
    var headTransform: CGAffineTransform { CGAffineTransform(translationX: 0, y: bob).concatenating(restTransform) }

    /// The same if it weren't licking.
    var restTransform: CGAffineTransform {
        CGAffineTransform(translationX: pose.slide, y: pose.depth).rotated(by: pose.tilt - edge.angle)
    }

    /// How far it is through this beat.
    var progress: Double { min(elapsed / (beat.hold * temperament.pace), 1) }

    /// The same for something that comes out of the mouth or the nose.
    var snoutTransform: CGAffineTransform { FaceArtist.snout(flex).concatenating(headTransform) }

    private func onHead(_ point: CGPoint) -> CGPoint { point.applying(headTransform.inverted()) }

    private var isVisible: Bool { !hasLeft && pose.depth > Self.depth(.hidden, edge) + 30 }

    private func isOnFace(_ point: CGPoint, margin: Double = 0) -> Bool {
        let p = onHead(point)
        return isVisible && hypot(p.x / (76 + margin), p.y / (60 + margin)) < 1
    }

    func catchesClick(at point: CGPoint) -> Bool { isOnFace(point) }

    // MARK: Being touched

    mutating func poke(at point: CGPoint) {
        guard state != .upset, isOnFace(point) else { return }
        if isFierce {
            // Go on, do that again.
            guard !hasAnswered else { return }
            hasAnswered = true
            return begin(Self.roar(pose.tilt < 0 ? -1 : 1) + [FaceBeat(hold: 0.5, depth: .hidden, open: 0.8, pupil: 0.6)])
        }
        // The second half of a double-click isn't another boop.
        if boops > 0, time - lastBoop < 0.5 { return }
        let p = onHead(point)
        // Where it is, or where it would be if the head looked straight ahead.
        let nose = FaceArtist.nose(flex)
        guard min(hypot(p.x, p.y - 22), hypot(p.x - nose.x, p.y - nose.y)) < 20, boops < Self.boopLimit - 1 else {
            return startle()
        }
        boops += 1
        lastBoop = time
        happenings.append(.noseBoop)
        flex.boop()
        settle()
        begin(Self.booped(pose.tilt < 0 ? 1 : -1))
    }
    private var lastBoop = 0.0

    mutating func collectHappenings() -> [Happening] {
        defer { happenings = [] }
        return happenings
    }

    /// Something gave it a fright.
    mutating func startle() {
        state = .upset
        // At home it has nowhere else to go, so it has another look.
        begin(Self.startled + (routine == nil ? [] : [FaceBeat(hold: 0.9, depth: .hidden),
                                                      FaceBeat(hold: 1.1, depth: .shy, open: 1.1, pupil: 0.8, ears: 0.4, spring: .lazy)]))
    }

    // MARK: Living here

    /// Stays for good, awake or asleep. Pet it, boop it or scare it, and it goes back to that.
    mutating func stay(asleep: Bool = false) {
        let s: Double = pose.tilt < 0 ? -1 : 1
        routine = asleep ? Self.asleep(s) : Self.awake(s)
        hasLeft = false
        resume()
    }

    /// It is wanted elsewhere.
    mutating func leave() {
        guard routine != nil else { return hasLeft = true }
        routine = nil
        settle()
        begin([FaceBeat(hold: 0.4, depth: .hidden, ears: 0.2, spring: Spring(response: 0.4, damping: 0.95))])
    }

    private mutating func resume() {
        guard let routine else { return }
        boops = 0
        settle()
        begin(routine, repeats: true)
    }

    private mutating func settle() {
        state = .looking
        stroking = Stroking()
        patience = 2.5
    }

    private mutating func begin(_ beats: [FaceBeat], repeats: Bool = false) {
        isDistracted = true
        // Being petted is no reason to leave home. A fright is.
        self.beats = routine == nil || state == .upset ? beats : beats.filter { $0.depth != .hidden }
        self.repeats = repeats
        index = 0
        elapsed = 0
    }

    // MARK: Moving

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        let dt = min(max(dt, 0), 0.1)
        if state != .upset, !isFierce {
            stroking.feel(cursor, isOver: isOnFace(cursor, margin: state == .basking ? 24 : 0), dt)
            if state == .looking, stroking.isPetting {
                state = .basking
                happenings.append(.petted)
                nextHeart = time
                begin(Self.bask(onHead(cursor).x < 0 ? -1 : 1), repeats: true)
            } else if state == .basking, stroking.pause > 0.9 {
                settle()
                begin(Self.contented(pose.tilt < 0 ? 1 : -1))
            }
        }
        remainder += dt
        while remainder >= PerformancePlayer.timeStep {
            remainder -= PerformancePlayer.timeStep
            step(PerformancePlayer.timeStep, cursor: cursor)
        }
    }

    private mutating func step(_ dt: Double, cursor: CGPoint) {
        time += dt
        for i in hearts.indices { hearts[i].age += dt }
        hearts.removeAll { $0.age >= Heart.lifetime }
        if beat.isSneezing, sneeze == nil {
            sneeze = 0
            poofCenter = CGPoint(x: pose.slide, y: pose.depth)
        } else { sneeze = sneeze.map { $0 + dt } }
        guard !hasLeft else { return }

        elapsed += dt
        while repeats || index < beats.count - 1, elapsed >= beat.hold * temperament.pace {
            if routine == nil, !repeats, index == beats.count - 2, state == .looking, patience > 0, isOnFace(cursor, margin: 90) {
                patience -= dt
                break
            }
            elapsed = max(elapsed - beat.hold * temperament.pace, 0)
            index = (index + 1) % beats.count
        }
        if routine != nil, !repeats, elapsed >= beat.hold * temperament.pace { resume() }

        let head = onHead(prey ?? cursor)
        let far = max(hypot(head.x, head.y), 1)
        let reach = min(far / 90, 1) / far
        let gaze = switch beat.gaze {
        case .cursor: CGPoint(x: head.x * reach, y: head.y * reach)
        case let .at(x, y): CGPoint(x: x, y: y)
        }
        var open = beat.open
        // Something about to pounce doesn't blink, nor does anyone who just went off.
        if open > 0.5, beat.pupil < 1.2, !isFierce, beat.fluff < 1, time > nextBlink {
            if time > nextBlink + 0.13 { nextBlink = time + .random(in: 1.8...4.2, using: &rng) }
            open = 0
        }
        // Leans its cheek into the hand.
        var slide = state == .basking ? min(max(cursor.x - pose.slide, -60), 60) * 0.2 : 0
        if beat.isWiggling { slide += 6 * sin(time * 2 * .pi * 3.4) }
        // From below, the mouth would open out of sight, or the head sink out of it.
        let stretch = edge != .bottom ? 0 : beat.gape > 1 ? 38 : beat.gape == 1 ? 10.0 : beat.gape > 0 || beat.isSneezing ? 14 : 0
        let nod = CGPoint(x: 0, y: edge == .bottom ? beat.nod * 0.6 : beat.nod).applying(CGAffineTransform(rotationAngle: -edge.angle))
        let target = FacePose(depth: Self.depth(beat.depth, edge) + stretch + nod.y, slide: slide + nod.x, tilt: beat.tilt + (beat.isShaking ? 0.2 * sin(time * 2 * .pi * 5) : 0), gaze: gaze, open: open,
                              pupil: beat.pupil, ears: beat.ears)
        temperament.tune(beat.spring).step(&pose.channels, &velocity, toward: target.channels, agility: Self.agility, dt: dt)
        Spring(response: 0.5, damping: 1).step(&jaw, &jawVelocity, toward: SIMD8(repeating: beat.gape),
                                               agility: SIMD8(repeating: 1), dt: dt)

        var dip = 0.0
        if case let .isLicked(strokes) = beat.paw { dip = 7 * Self.nodding((progress * strokes).truncatingRemainder(dividingBy: 1)) }
        let bobbed = (dip - bob) * min(dt * 40, 1)
        bob += bobbed

        // The head follows the eyes, unless they are shut because of a hand, or
        // it is on its way home. Nobody looks around with their mouth wide open.
        var speed = CGPoint(x: velocity[1], y: velocity[0]).applying(CGAffineTransform(rotationAngle: edge.angle))
        speed.y += 0.6 * bobbed / dt
        let isPetted = state == .basking, follows = isPetted || beat.depth == .hidden ? 0.3 : 1 - 0.8 * min(max(yawn, 0), 1)
        flex.step(dt, gaze: CGPoint(x: gaze.x * follows, y: gaze.y * follows), press: isPetted ? min(max(onHead(cursor).x / 50, -1), 1) : touch.cheek,
                  isContent: beat.isContent, speed: speed, spin: velocity[2], fluff: beat.fluff, fold: (max(-touch.ear, 0), max(touch.ear, 0)), isIdle: state == .looking && beat.depth != .hidden && beat.ears > 0 && !beat.isWiggling && beat.fluff == 0 && (beat.paw == nil || beat.paw == .waits))

        // Chin up with the tongue.
        flex.turn.y += 0.075 * bob

        if state == .basking, time >= nextHeart {
            let side: Double = Bool.random(using: &rng) ? 1 : -1
            hearts.append(Heart(start: CGPoint(x: side * .random(in: 48...82, using: &rng), y: .random(in: -24...6, using: &rng)),
                                center: CGPoint(x: pose.slide, y: pose.depth), sway: .random(in: 0...6, using: &rng)))
            nextHeart = time + .random(in: 0.35...0.6, using: &rng)
        }
        if routine == nil, !repeats, index == beats.count - 1, pose.depth < Self.depth(.hidden, edge) + 4 { hasLeft = true }
    }
}
