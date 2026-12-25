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
        let omega = Self.agility * (2 * .pi / spring.response)
        let pull = (target.channels - pose.channels) * omega * omega
        let drag = velocity * omega * (2 * spring.damping)
        velocity += (pull - drag) * dt
        pose.channels += velocity * dt
    }
}
