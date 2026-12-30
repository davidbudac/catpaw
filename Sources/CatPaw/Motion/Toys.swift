import CoreGraphics

/// Drops a fish at the cursor. The paw finds it and takes it home.
struct TreatPlayer: Visitor {
    let edge: Edge
    private var paw: PerformancePlayer
    /// Where the fish is; it lands where the cursor first was.
    private(set) var fish: CGPoint?
    /// From the palm to the fish, once the paw has it.
    private var grip: SIMD2<Double>?
    private(set) var time = 0.0
    private var flex = ToyFlex(ToyArtist.fishtail)
    private var happenings: [Happening] = []

    init(edge: Edge, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.edge = edge
        let beats = Choreography.fetch(Bool.random(using: &rng) ? 1 : -1)
        paw = PerformancePlayer(Performance(move: .investigate, parts: [.init(beats: beats)]), temperament: temperament)
    }

    var hasLeft: Bool { paw.hasLeft }
    var isFinished: Bool { paw.isFinished }
    var isPurring: Bool { false }
    /// 1 while it falls toward the desktop, 0 once it lies there.
    var height: Double { max(1 - time / 0.3, 0) }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        time += min(max(dt, 0), 0.1)
        let lying = fish ?? Self.landing(near: cursor)
        fish = lying
        let hadLeft = paw.hasLeft
        paw.advance(dt, cursor: grip.map { CGPoint(x: lying.x - $0.x, y: lying.y - $0.y) } ?? lying)
        let palm = paw.paws[0].body.pose.palm
        if let held = grip.map(paw.paws[0].tuck) {
            grip = held
            fish = CGPoint(x: palm.x + held.x, y: palm.y + held.y)
        } else if paw.paws[0].index >= Choreography.fetchPull {
            grip = SIMD2(lying.x - palm.x, lying.y - palm.y)
        }
        if let fish { flex.step(min(max(dt, 0), 0.1), at: fish, angle: -edge.angle - 0.35, isFalling: height > 0) }
        if !hadLeft, paw.hasLeft { happenings.append(.treat) }
    }

    /// Somewhere the paw can get at.
    private static func landing(near cursor: CGPoint) -> CGPoint {
        let palm = Reach.palm(touching: CGPoint(x: cursor.x, y: max(cursor.y, 110)))
        let angle = atan2(palm.x, palm.y + Reach.shoulderDepth)
        return CGPoint(x: palm.x + sin(angle) * Reach.toes, y: palm.y + cos(angle) * Reach.toes)
    }

    /// Nothing comes between a cat and its fish.
    mutating func poke(at point: CGPoint) {}
    func catchesClick(at point: CGPoint) -> Bool { false }

    mutating func collectHappenings() -> [Happening] {
        defer { happenings = [] }
        return happenings
    }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        var drawings = paw.drawings(look, in: transform)
        if let fish, !hasLeft {
            let local = CGAffineTransform(translationX: fish.x, y: fish.y).rotated(by: -edge.angle - 0.35)
                .scaledBy(x: 1 + 0.7 * height, y: 1 + 0.7 * height)
            // Under the paw, but over its prints.
            drawings.insert(Drawing(shapes: ToyArtist.fish(local.concatenating(transform), flex: flex), lift: 0.15 + height,
                                    opacity: min(time / 0.12, 1)),
                            at: paw.prints.count)
        }
        return drawings
    }
}

/// Turns the cursor into a red dot, and lets the cat have at it.
struct LaserPlayer: Visitor {
    private var paw: PerformancePlayer
    private var dot = CGPoint.zero
    private(set) var brightness = 0.0

    init(temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        let side: Double = Bool.random(using: &rng) ? 1 : -1
        let beats = Choreography.pounce(side, times: 8, using: &rng)
        paw = PerformancePlayer(Performance(move: .chase, parts: [.init(beats: beats)]), temperament: temperament)
    }

    var hasLeft: Bool { paw.hasLeft }
    var isFinished: Bool { paw.isFinished }
    var isPurring: Bool { false }
    var needsWholeScreen: Bool { true }
    var time: Double { paw.time }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        dot = cursor
        let isOn = !paw.paws[0].isLeaving
        brightness = min(max(brightness + (isOn ? dt : -dt) / 0.25, 0), 1)
        paw.advance(dt, cursor: cursor)
    }

    /// Clicking switches the laser off.
    mutating func poke(at point: CGPoint) { paw.flinch() }
    func catchesClick(at point: CGPoint) -> Bool { false }
    mutating func collectHappenings() -> [Happening] { [] }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        // On top of the paw, like light.
        paw.drawings(look, in: transform) + (brightness > 0 ? ToyArtist.laser(at: dot, brightness: brightness, transform) : [])
    }
}
