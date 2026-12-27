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

    mutating func wear(_ look: Look) { face.wear(look) }
    mutating func poke(at point: CGPoint) { isPouncing ? paw.poke(at: point) : face.poke(at: point) }
    func catchesClick(at point: CGPoint) -> Bool { face.catchesClick(at: point) }
    mutating func collectHappenings() -> [Happening] { face.collectHappenings() }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        isPouncing ? paw.drawings(look, in: transform) : face.drawings(look, in: transform)
    }
}

/// Licks a paw, wipes an ear with it, and stops when it sees you looking.
struct WashPlayer: Visitor {
    let edge: Edge
    private(set) var face: FacePlayer
    private(set) var paw: PawPlayer
    /// The cheek it is working on, in the head's upright frame.
    private let side: Double
    private var remainder = 0.0

    private enum Task { case nothing, licking, wiping, caught, leaving }
    private var task = Task.nothing

    init(edge: Edge, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.edge = edge
        let either: Double = Bool.random(using: &rng) ? 1 : -1
        // From the side, only one cheek is out here.
        side = switch edge {
        case .top, .bottom: either
        case .left: 1
        case .right: -1
        }
        // The arm comes out below the head, or next to it, but behind the same notch.
        let shoulder: Double = switch edge {
        case .top: 34 * side
        case .bottom: -34 * side
        case .left: -46
        case .right: 46
        }
        face = FacePlayer(.washing, edge: edge, side: side, temperament: temperament, using: &rng)
        paw = PawPlayer(.init(shoulder: shoulder, beats: Choreography.withdraw), temperament: temperament)
        paw.interrupt(with: Choreography.withdraw, repeats: true)
    }

    var time: Double { face.time }
    var hasLeft: Bool { face.hasLeft && paw.isFinished }
    var isFinished: Bool { face.isFinished && paw.isFinished }
    var isPurring: Bool { face.isPurring }

    mutating func wear(_ look: Look) { face.wear(look) }
    mutating func poke(at point: CGPoint) { face.poke(at: point) }
    func catchesClick(at point: CGPoint) -> Bool { face.catchesClick(at: point) }
    mutating func collectHappenings() -> [Happening] { face.collectHappenings() }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        remainder += min(max(dt, 0), 0.1)
        while remainder >= PerformancePlayer.timeStep {
            remainder -= PerformancePlayer.timeStep
            face.advance(PerformancePlayer.timeStep, cursor: cursor)
            let next = nextTask
            if next != task {
                task = next
                let isBusy = next != .nothing && next != .leaving
                paw.interrupt(with: isBusy ? Choreography.wipe : Choreography.withdraw, repeats: next != .leaving)
            }
            paw.step(PerformancePlayer.timeStep, cursor: spot.applying(face.headTransform))
        }
    }

    private var nextTask: Task {
        guard !face.isDistracted, !face.hasLeft else { return .leaving }
        return switch face.index {
        case 0: .nothing
        case 1, 3: .licking
        case 2, 4: .wiping
        case 5: .caught
        default: .leaving
        }
    }

    /// Where its toes go, in the head's upright frame.
    private var spot: CGPoint {
        switch task {
        case .wiping:
            // Over the ear and down the cheek.
            let s = 0.5 - 0.5 * cos(face.time * 2 * .pi * 2)
            return CGPoint(x: side * (50 - 6 * s), y: -34 + 48 * s)
        case .caught: return CGPoint(x: side * 50, y: 56)
        // Beside the mouth, so that the tongue gets at it.
        default: return CGPoint(x: side * 37, y: 52)
        }
    }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        var drawings = face.drawings(look, in: transform)
        guard !paw.isFinished else { return drawings }
        // Next to the mouth, not in front of it.
        let aside = CGFloat(side) * (look.design?.kind.artist.elbowRoom ?? 0), turn = face.headTransform
        drawings.append(paw.drawing(look, in: CGAffineTransform(translationX: turn.a * aside, y: turn.b * aside).concatenating(transform)))
        if task == .licking || task == .caught {
            // Long strokes, and stuck halfway when caught.
            let reach = task == .caught ? 0.45 : 0.5 + 0.5 * sin(face.time * 2 * .pi * 2.6)
            let mouth = face.headTransform.concatenating(transform)
            let own = look.design?.tongue(toward: side, reach: reach, transform: mouth) ?? []
            drawings.append(Drawing(shapes: own.isEmpty ? [FaceArtist.tongue(toward: side, reach: reach, transform: mouth)] : own, lift: nil))
        }
        return drawings
    }
}
