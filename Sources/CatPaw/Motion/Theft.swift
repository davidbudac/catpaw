import CoreGraphics

/// Something you kept is lying about, and the paw wants it back. Click it in
/// time and it stays yours.
struct TheftPlayer: Visitor {
    let edge: Edge
    let gift: Gift
    private(set) var paw: PawPlayer
    /// The middle of the loot.
    private(set) var spot: CGPoint
    /// Seconds since you saved it.
    private(set) var saved: Double?
    private var flex: ToyFlex
    private(set) var time = 0.0
    /// Where it lies until it is dragged off.
    private let bed: CGPoint
    /// How it lies, relative to the screen.
    private var tilt: Double
    /// From the palm to the loot and how far it is turned, both as seen by the
    /// paw, so that it swings along with it.
    private var grip: (offset: SIMD2<Double>, tilt: Double)?
    /// How far the toes have closed.
    private var curl = 0.0
    private let side: Double
    /// It stops dead while you are close enough to notice.
    private(set) var isFrozen = false
    /// How much longer it can keep that up, all told.
    private var nerve = 2.2
    private var remainder = 0.0
    private var happenings: [Happening] = []

    /// Room for the loot, and for the hearts when you save it.
    static let margin = 60.0

    init(_ gift: Gift, edge: Edge, in room: CGRect, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.gift = gift
        flex = ToyFlex(gift.end)
        self.edge = edge
        let toss: Double = Bool.random(using: &rng) ? 1 : -1, aside = Double.random(in: 25...75, using: &rng)
        // Next to a corner there is only room on one side.
        let fits = (room.minX + Self.margin...room.maxX - Self.margin).contains(toss * aside)
        side = fits ? toss : -toss
        bed = CGPoint(x: side * aside, y: .random(in: 155...185, using: &rng))
        spot = bed
        tilt = -edge.angle + 0.18 * side
        paw = PawPlayer(.init(beats: Choreography.steal(side)), temperament: temperament)
    }

    var hasLeft: Bool { paw.isFinished }
    var isFinished: Bool { hasLeft && saved.map { $0 >= GiftPlayer.farewell } ?? true }
    var isPurring: Bool { false }
    var isGrabbing: Bool { grip != nil }

    /// 1 as it drops onto the desktop, 0 once it lies there.
    private var height: Double { max(1 - time / 0.3, 0) }

    private func isOnLoot(_ point: CGPoint) -> Bool {
        saved == nil && !hasLeft && spot.y > 0 && hypot(point.x - spot.x, point.y - spot.y) < GiftPlayer.radius
    }

    func catchesClick(at point: CGPoint) -> Bool { isOnLoot(point) }

    /// Hey, that's mine.
    mutating func poke(at point: CGPoint) {
        guard isOnLoot(point) else { return }
        saved = 0
        grip = nil
        happenings.append(.rescue)
        // If it hasn't come out yet, it was never here.
        let isOut = paw.body.pose.y > Pose.hiddenDepth
        paw.interrupt(with: isOut ? Choreography.caught(side) : Choreography.flinch)
    }

    mutating func collectHappenings() -> [Happening] {
        defer { happenings = [] }
        return happenings
    }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        remainder += min(max(dt, 0), 0.1)
        while remainder >= PerformancePlayer.timeStep {
            remainder -= PerformancePlayer.timeStep
            step(PerformancePlayer.timeStep, cursor: cursor)
        }
    }

    private mutating func step(_ dt: Double, cursor: CGPoint) {
        time += dt
        let hadLeft = hasLeft
        saved? += dt
        defer { flex.step(dt, at: spot, angle: tilt, isFalling: height > 0) }
        watch(cursor, dt)
        guard !isFrozen else { return }
        paw.step(dt, cursor: bed)
        let isClosing = saved == nil && paw.index >= Choreography.stealGrab
        curl = min(max(curl + (isClosing ? dt : -dt) / 0.16, 0), 1)
        guard saved == nil else { return }

        let palm = paw.body.pose.palm, heading = paw.heading
        // Only once the toes have closed does it come along.
        if grip == nil, curl == 1 {
            grip = (paw.grip(on: spot), tilt + heading)
        }
        if let held = grip {
            // Held out by the toes, it would still show when the paw has gone,
            // so it slips further under on its way out.
            let length = (held.offset * held.offset).sum().squareRoot(), room = max(46 + palm.y * 0.7, 0)
            let offset = paw.tuck(length > room ? held.offset * (room / length) : held.offset)
            grip?.offset = offset
            spot = paw.held(offset)
            tilt = held.tilt - heading
        }
        if !hadLeft, hasLeft { happenings.append(.theft) }
    }

    /// Not moving. Nothing to see here.
    private mutating func watch(_ cursor: CGPoint, _ dt: Double) {
        let distance = min(paw.distance(to: cursor), hypot(cursor.x - paw.toes.x, cursor.y - paw.toes.y))
        // Nobody freezes behind the edge, nor once they are nearly home.
        let isOut = paw.body.pose.y > -20 && !paw.isLeaving
        isFrozen = saved == nil && isOut && nerve > 0 && distance < (isFrozen ? 115 : 90)
        if isFrozen { nerve -= dt }
    }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        var drawings: [Drawing] = []
        let place = CGAffineTransform(translationX: spot.x, y: spot.y)
        if saved == nil, !hasLeft {
            let size = GiftPlayer.size * (1 + 0.7 * height)
            let shapes = GiftArtist.shapes(gift, flex: flex, transform: place.rotated(by: tilt).scaledBy(x: size, y: size).concatenating(transform))
            drawings.append(Drawing(shapes: shapes, lift: 0.1 + height, opacity: min(time / 0.12, 1)))
        }
        if !hasLeft { drawings.append(paw.drawing(look, curl: curl, in: transform)) }
        if let saved {
            let upright = place.rotated(by: -edge.angle).scaledBy(x: GiftPlayer.size, y: GiftPlayer.size)
            drawings += GiftPlayer.farewell(to: gift, after: saved, at: upright, in: transform)
        }
        return drawings
    }
}
