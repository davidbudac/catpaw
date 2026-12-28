import CoreGraphics
import Foundation

/// Lies in wait with only its toes showing. Come too close and it goes still,
/// then hooks the cursor in a flash and makes off with it, unless you pull.
struct SnatchPlayer: Visitor {
    private(set) var paw: PawPlayer
    private(set) var time = 0.0
    /// Where the cursor is held; `Stage` keeps the real one there.
    private(set) var hold: CGPoint?

    private enum Game { case waiting, stalking, hauling, leaving }
    private var game = Game.waiting
    private let side: Double
    private let room: CGRect
    /// How much longer it will wait for you.
    private var patience = 5.0
    private var tries = 0
    /// How far the toes have closed.
    private var curl = 0.0
    /// From the palm to the cursor, as seen by the paw.
    private var grip = SIMD2<Double>(0, SnatchPlayer.clawTips)
    /// How far you have pulled the cursor out of its claws.
    private var slack = SIMD2<Double>.zero
    private var isBusy = false
    private var remainder = 0.0
    private var happenings: [Happening] = []

    /// From the palm to the tips of the claws when it has something.
    private static let clawTips = 46.0
    /// Further from the claws than this and it has missed.
    private static let catching = 34.0
    /// Pull this far and it is yours again. It holds on against a nudge.
    static let grasp = 28.0

    init(in room: CGRect, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.room = room
        // From the roomier side, next to a corner.
        let toss: Double = Bool.random(using: &rng) ? 1 : -1
        side = min(room.maxX, -room.minX) > 130 ? toss : room.maxX > -room.minX ? 1 : -1
        paw = PawPlayer(.init(beats: Choreography.lieInWait(side)), temperament: temperament)
        paw.interrupt(with: Choreography.lieInWait(side), repeats: true)
    }

    /// Too close for its own good, but clear of the menu bar and the Dock.
    static func isTempting(_ cursor: CGPoint) -> Bool {
        (75...190).contains(cursor.y) && abs(cursor.x) < 125
    }

    var hasLeft: Bool { paw.isFinished }
    var isFinished: Bool { hasLeft }
    var isPurring: Bool { false }
    func catchesClick(at point: CGPoint) -> Bool { false }

    mutating func collectHappenings() -> [Happening] {
        defer { happenings = [] }
        return happenings
    }

    /// A click is something you meant to do.
    mutating func poke(at point: CGPoint) {
        if hold != nil {
            escape()
        } else if paw.distance(to: point) < PerformancePlayer.touch {
            leave(Choreography.flinch)
        }
    }

    mutating func letGo() {
        isBusy = true
        if game == .stalking || hold != nil { leave(Choreography.withdraw) }
    }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        let dt = min(max(dt, 0), 0.1)
        if let hold {
            slack += SIMD2(cursor.x - hold.x, cursor.y - hold.y)
            if (slack * slack).sum().squareRoot() > Self.grasp { escape() }
        }
        remainder += dt
        while remainder >= PerformancePlayer.timeStep {
            remainder -= PerformancePlayer.timeStep
            step(PerformancePlayer.timeStep, cursor: cursor)
        }
        isBusy = false
    }

    private mutating func step(_ dt: Double, cursor: CGPoint) {
        time += dt
        paw.step(dt, cursor: cursor)
        let isClosing = game == .stalking && paw.index >= Choreography.stalkGrab || hold != nil
        curl = min(max(curl + (isClosing ? dt / 0.08 : -dt / 0.12), 0), 1)

        switch game {
        case .waiting:
            patience -= dt
            if Self.isTempting(cursor), !isBusy, time > 0.5 {
                game = .stalking
                paw.interrupt(with: Choreography.stalk(side) + Choreography.withdraw)
            } else if patience <= 0 {
                leave(Choreography.withdraw)
            }
        case .stalking:
            if paw.index < Choreography.stalkPounce, !Self.isTempting(cursor) {
                // You moved on. It was never here.
                game = .waiting
                paw.interrupt(with: Choreography.lieInWait(side), repeats: true)
            } else if curl == 1 {
                pounce(on: cursor)
            }
        case .hauling:
            if paw.index >= Choreography.haulLetGo {
                hold = nil
                game = .leaving
            } else {
                drag(dt)
            }
        case .leaving: break
        }
    }

    /// The toes have closed. On anything?
    private mutating func pounce(on cursor: CGPoint) {
        let claws = paw.held(SIMD2(0, Self.clawTips))
        if hypot(claws.x - cursor.x, claws.y - cursor.y) < Self.catching {
            game = .hauling
            hold = cursor
            grip = paw.grip(on: cursor)
            slack = .zero
            happenings.append(.snatch)
            paw.interrupt(with: Choreography.haul(side), focus: cursor)
        } else if tries == 0, Self.isTempting(cursor) {
            tries += 1
            paw.interrupt(with: Choreography.stalk(side) + Choreography.withdraw, startingAt: Choreography.stalkPounce)
        } else {
            leave(Choreography.outpulled(side))
        }
    }

    private mutating func drag(_ dt: Double) {
        // Settles between the claws, and drags you back if you stop pulling.
        grip += (SIMD2(0, Self.clawTips) - grip) * min(dt * 9, 1)
        slack *= max(1 - dt * 3, 0)
        let point = paw.held(grip)
        // Never onto the edge itself, where the Dock and hot corners are.
        let bounds = room.insetBy(dx: 12, dy: 12)
        hold = CGPoint(x: min(max(point.x + slack.x, bounds.minX), bounds.maxX), y: min(max(point.y + slack.y, 40), bounds.maxY))
    }

    private mutating func escape() { leave(Choreography.outpulled(side)) }

    private mutating func leave(_ beats: [Beat]) {
        hold = nil
        guard game != .leaving else { return }
        game = .leaving
        paw.interrupt(with: beats)
    }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        hasLeft ? [] : [paw.drawing(look, curl: curl, in: transform)]
    }
}
