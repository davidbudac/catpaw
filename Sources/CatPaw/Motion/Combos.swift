import CoreGraphics
import Foundation

/// Stares, wiggles, ducks, and goes for the cursor. Pet it while it stares
/// and it forgets what it came for.
struct HuntPlayer: Visitor {
    private(set) var face: FacePlayer
    private(set) var paw: PerformancePlayer

    init(edge: Edge, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        face = FacePlayer(.stalking, edge: edge, temperament: temperament, using: &rng)
        let beats = Choreography.ambushed(Bool.random(using: &rng) ? 1 : -1)
        paw = PerformancePlayer(Performance(move: .chase, parts: [.init(beats: beats)]), temperament: temperament)
    }

    private var isPouncing: Bool { face.hasLeft && !face.isDistracted }
    var time: Double { face.time + paw.time }
    var hasLeft: Bool { face.hasLeft && (face.isDistracted || paw.hasLeft) }
    var isFinished: Bool { face.isFinished && (face.isDistracted || paw.isFinished) }
    var isPurring: Bool { face.isPurring }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        isPouncing ? paw.advance(dt, cursor: cursor) : face.advance(dt, cursor: cursor)
    }

    mutating func poke(at point: CGPoint) { isPouncing ? paw.poke(at: point) : face.poke(at: point) }
    func catchesClick(at point: CGPoint) -> Bool { face.catchesClick(at: point) }
    mutating func collectHappenings() -> [Happening] { face.collectHappenings() }
    mutating func keepStill() { face.keepStill() }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        isPouncing ? paw.drawings(look, in: transform) : face.drawings(look, in: transform)
    }
}

/// Finds its own tail and can't leave it alone.
struct ChaseTailPlayer: Visitor {
    private(set) var tail: TailPlayer
    private(set) var paw: PawPlayer
    private(set) var time = 0.0
    /// How often it got the tip.
    private(set) var hits = 0
    /// Where the tail comes out, next to the arm.
    private let root: Double
    /// The tip of the tail, or where it was when the paw came down.
    private var spot = CGPoint.zero
    private var lastHit = 0
    private var remainder = 0.0

    /// Room for the arm, and for the tail when it is pulled aside.
    static let halfWidth: CGFloat = 100

    init(temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        let side: Double = Bool.random(using: &rng) ? 1 : -1
        root = -18 * side
        tail = TailPlayer(temperament: temperament, using: &rng)
        paw = PawPlayer(.init(shoulder: 46 * side, beats: Choreography.batTail(side)), temperament: temperament)
    }

    var hasLeft: Bool { tail.hasLeft && paw.isFinished }
    var isFinished: Bool { hasLeft }
    var isPurring: Bool { false }
    var tip: CGPoint { CGPoint(x: tail.tip.x + root, y: tail.tip.y) }

    private func beside(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x - root, y: point.y) }

    /// The tail minds more than the paw does.
    mutating func poke(at point: CGPoint) {
        let wasPulled = tail.isPulled
        tail.poke(at: beside(point))
        if tail.isPulled {
            if !wasPulled { paw.flinch() }
        } else if paw.distance(to: point) < PerformancePlayer.touch {
            paw.flinch()
            tail.leave()
        }
    }

    mutating func release() { tail.release() }
    func catchesClick(at point: CGPoint) -> Bool { tail.catchesClick(at: beside(point)) }
    mutating func collectHappenings() -> [Happening] { tail.collectHappenings() }
    mutating func keepStill() { tail.keepStill() }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        remainder += min(max(dt, 0), 0.1)
        while remainder >= PerformancePlayer.timeStep {
            remainder -= PerformancePlayer.timeStep
            time += PerformancePlayer.timeStep
            tail.advance(PerformancePlayer.timeStep, cursor: beside(cursor))
            step(PerformancePlayer.timeStep)
        }
    }

    private mutating func step(_ dt: Double) {
        let isLost = paw.index >= Choreography.tailLost
        if !isLost, !paw.isTapping { spot = tip }
        // It hovers short of the tip. Too close to the edge, that would show beside the notch.
        paw.step(dt, cursor: paw.isTapping ? spot : CGPoint(x: spot.x, y: max(spot.y, 122)))
        guard !isLost, paw.isTapping, paw.index != lastHit, hypot(paw.toes.x - spot.x, paw.toes.y - spot.y) < 14 else { return }
        lastHit = paw.index
        hits += 1
        // It takes only so much of this.
        if hits < 3 { tail.flick() } else { tail.leave() }
    }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        tail.drawings(look, in: CGAffineTransform(translationX: root, y: 0).concatenating(transform))
            + (paw.isFinished ? [] : [paw.drawing(look, in: transform)])
    }
}
