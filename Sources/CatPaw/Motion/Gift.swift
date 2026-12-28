import CoreGraphics

/// Things a cat might think you need.
enum Gift: String, CaseIterable {
    case button, feather, leaf, shell, acorn, bottleCap, key, mouse

    var title: String {
        switch self {
        case .button: "Button"
        case .feather: "Feather"
        case .leaf: "Leaf"
        case .shell: "Seashell"
        case .acorn: "Acorn"
        case .bottleCap: "Bottle Cap"
        case .key: "Somebody’s Key"
        case .mouse: "Mouse (Toy)"
        }
    }
}

/// Pushes something out from behind the edge and leaves it there. Click it to
/// keep it; otherwise the paw comes back for it.
struct GiftPlayer: Visitor {
    let edge: Edge
    let gift: Gift
    private(set) var paw: PawPlayer
    /// The middle of the gift.
    private(set) var spot = CGPoint(x: 0, y: -60)
    /// From the palm to the gift, while the paw has it.
    private var grip: SIMD2<Double>? = SIMD2(0, GiftPlayer.hold)
    /// Seconds since you took it.
    private(set) var kept: Double?
    private(set) var time = 0.0
    private let side: Double
    private var remainder = 0.0
    private var happenings: [Happening] = []

    private static let hold = 46.0
    private static let radius = 34.0
    private static let size = 1.2
    private static let farewell = 1.1

    init(_ gift: Gift, edge: Edge, temperament: Temperament, using rng: inout some RandomNumberGenerator) {
        self.gift = gift
        self.edge = edge
        side = Bool.random(using: &rng) ? 1 : -1
        paw = PawPlayer(.init(beats: Choreography.offer(side)), temperament: temperament)
    }

    var hasLeft: Bool { paw.isFinished }
    var isFinished: Bool { hasLeft && kept.map { $0 >= Self.farewell } ?? true }
    var isPurring: Bool { false }

    private func isOnGift(_ point: CGPoint) -> Bool {
        kept == nil && !hasLeft && spot.y > 0 && hypot(point.x - spot.x, point.y - spot.y) < Self.radius
    }

    func catchesClick(at point: CGPoint) -> Bool { isOnGift(point) }

    /// For me? You shouldn't have.
    mutating func poke(at point: CGPoint) {
        guard isOnGift(point) else { return }
        kept = 0
        grip = nil
        happenings.append(.gift)
        paw.interrupt(with: Choreography.pleased(side))
    }

    mutating func collectHappenings() -> [Happening] {
        defer { happenings = [] }
        return happenings
    }

    mutating func advance(_ dt: Double, cursor: CGPoint) {
        remainder += min(max(dt, 0), 0.1)
        while remainder >= PerformancePlayer.timeStep {
            remainder -= PerformancePlayer.timeStep
            step(PerformancePlayer.timeStep)
        }
    }

    private mutating func step(_ dt: Double) {
        time += dt
        paw.step(dt, cursor: spot)
        guard kept == nil else {
            kept! += dt
            return
        }
        let palm = paw.body.pose.palm
        switch paw.index {
        case Choreography.offerLetGo..<Choreography.offerTakeBack: grip = nil
        case Choreography.offerTakeBack...: grip = paw.tuck(grip ?? SIMD2(spot.x - palm.x, spot.y - palm.y))
        default: break
        }
        if let grip { spot = CGPoint(x: palm.x + grip.x, y: palm.y + grip.y) }
    }

    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        var drawings: [Drawing] = []
        let upright = CGAffineTransform(translationX: spot.x, y: spot.y).rotated(by: -edge.angle).scaledBy(x: Self.size, y: Self.size)
        if kept == nil, !hasLeft {
            let shapes = look.things.gift(gift, upright.rotated(by: 0.18 * side).concatenating(transform))
            drawings.append(Drawing(shapes: shapes, lift: 0.1))
        }
        // It slides things along under its toes, so the beans are underneath.
        if !hasLeft { drawings.append(paw.drawing(look, palmDown: true, in: transform)) }
        if let kept, kept < Self.farewell {
            // Up it goes, with a little gratitude on either side.
            let s = kept / Self.farewell, fade = min((1 - s) / 0.45, 1)
            let rise = upright.translatedBy(x: 0, y: -34 * (1 - pow(1 - s, 3)))
            let size = 1 + 0.35 * sin(min(s * 3, 1) * .pi / 2)
            drawings.append(Drawing(shapes: look.things.gift(gift, rise.scaledBy(x: size, y: size).concatenating(transform)),
                                    lift: 0.6, opacity: fade))
            let hearts = [-1.0, 1].flatMap { side in
                let size = 0.5 + 0.4 * min(s * 4, 1)
                return look.things.heart(rise.translatedBy(x: 34 * side, y: -8 - 26 * s).scaledBy(x: size, y: size).concatenating(transform))
            }
            drawings.append(Drawing(shapes: hearts, lift: nil, opacity: fade))
        }
        return drawings
    }
}
