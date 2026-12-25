import Foundation

/// A damped spring described the way animators think about it.
struct Spring: Equatable {
    /// Roughly how long the spring takes to arrive, in seconds.
    var response: Double
    /// 1 settles without overshoot; lower values bounce.
    var damping: Double

    static let lazy = Spring(response: 0.62, damping: 0.95)
    static let easy = Spring(response: 0.40, damping: 0.86)
    static let brisk = Spring(response: 0.25, damping: 0.78)
    static let quick = Spring(response: 0.15, damping: 0.74)

    /// Moves eight channels one step toward `target`. Channels with a higher
    /// `agility` settle faster.
    func step(_ value: inout SIMD8<Double>, _ velocity: inout SIMD8<Double>, toward target: SIMD8<Double>,
              agility: SIMD8<Double>, dt: Double) {
        let omega = agility * (2 * .pi / response)
        let pull = (target - value) * omega * omega
        let drag = velocity * omega * (2 * damping)
        velocity += (pull - drag) * dt
        value += velocity * dt
    }
}

/// A pose with momentum. Because velocity survives a change of target, moves
/// flow into each other instead of stopping at every keyframe.
struct SpringPose {
    var pose: Pose
    private(set) var velocity = SIMD8<Double>(repeating: 0)

    init(_ pose: Pose) { self.pose = pose }

    /// Fingers are lighter than arms: articulation settles faster than position.
    private static let agility = SIMD8<Double>(1, 1, 1.35, 1, 1.5, 1.6, 1.45, 1)

    mutating func step(toward target: Pose, spring: Spring, dt: Double) {
        spring.step(&pose.channels, &velocity, toward: target.channels, agility: Self.agility, dt: dt)
    }
}
