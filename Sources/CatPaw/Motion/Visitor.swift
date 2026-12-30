import CoreGraphics

/// Any part of the cat that comes out, and whatever it has with it.
///
/// Points are in the perch's local frame, in paw units.
protocol Visitor {
    mutating func advance(_ dt: Double, cursor: CGPoint)
    /// The mouse button went down at `point`, which may be nowhere near.
    mutating func poke(at point: CGPoint)
    /// The button of a click that was caught has come up again.
    mutating func release()
    /// Whether a click at `point` must not reach what is underneath.
    func catchesClick(at point: CGPoint) -> Bool

    /// Seconds since it came out.
    var time: Double { get }
    /// The cat is gone, though it may have left something that is still fading.
    var hasLeft: Bool { get }
    var isFinished: Bool { get }
    var isPurring: Bool { get }
    mutating func collectHappenings() -> [Happening]

    /// Where it is holding the cursor, while it has it.
    var hold: CGPoint? { get }
    /// Called before `advance` while a mouse button is down: hands off.
    mutating func letGo()

    /// Without small movements of its own, for those who would rather not see them.
    mutating func keepStill()

    /// Whether it draws beyond the reach of a paw.
    var needsWholeScreen: Bool { get }

    /// Back to front.
    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing]
}

extension Visitor {
    mutating func release() {}
    var hold: CGPoint? { nil }
    mutating func letGo() {}
    mutating func keepStill() {}
    var needsWholeScreen: Bool { false }
}

/// Things a cat would remember.
enum Happening: String, CaseIterable {
    case petted, highFive, noseBoop, treat, yarn, gift, theft, rescue, snatch, tailPull
}

/// Tells a cursor that rubs from one that rests or just passes by.
struct Stroking {
    /// Seconds of stroking so far; fades when the hand stops or leaves.
    private var warmth = 0.0
    private var last: CGPoint?
    private var sinceMoved = Double.infinity
    /// Seconds since the last stroke.
    private(set) var pause = 0.0

    /// Long enough that a cursor passing over doesn't count.
    var isPetting: Bool { warmth >= 0.35 }

    mutating func feel(_ cursor: CGPoint, isOver: Bool, _ dt: Double) {
        // The mouse may report less often than the display refreshes.
        let moved = last.map { hypot(cursor.x - $0.x, cursor.y - $0.y) > 0.1 } ?? false
        last = cursor
        sinceMoved = moved ? 0 : sinceMoved + dt
        let isStroking = isOver && sinceMoved < 0.1
        warmth = max(warmth + (isStroking ? dt : -dt), 0)
        pause = isStroking ? 0 : pause + dt
    }
}
