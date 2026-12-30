import CoreGraphics

/// What a paw does without meaning to: toes stay behind and spread when it
/// stops, beans wobble, and the arm bends the other way. Like `FaceFlex`, it
/// only follows. The palm is where the pose says, and so are the prints.
struct PawFlex {
    /// How far the toes point sideways, in radians.
    var trail = 0.0
    /// On top of the pose's own.
    var splay = 0.0, bow = 0.0
    /// How far the beans have slipped, seen with the toes up +y.
    var beans = CGPoint.zero
    /// 1 is a bean pressed flat.
    var press = 0.0

    private var value = SIMD8<Double>.zero, speed = SIMD8<Double>.zero
    private var wasUp = false

    /// Toes, spread, arm, beans across and along, press.
    private static let agility = SIMD8<Double>(4.2, 4.6, 2.6, 3.6, 3.6, 5, 1, 1)

    init() {}

    mutating func step(_ dt: Double, body: SpringPose) {
        let pose = body.pose, velocity = body.velocity, depth = pose.y + Reach.shoulderDepth, length = max(hypot(pose.x, depth), 40)
        let across = soft((velocity[0] * depth - velocity[1] * pose.x) / length / 560), along = soft((velocity[0] * pose.x + velocity[1] * depth) / length / 800)
        let target = SIMD8(-0.3 * across, -0.9 * abs(along), -0.4 * across, -3.6 * across, -3.4 * along, 0, 0, 0)
        // Down on something.
        let isUp = pose.lift > 0.14
        if wasUp, !isUp, velocity[6] < -0.6 {
            speed[1] += 14
            speed[5] += 26
        }
        wasUp = isUp
        Spring(response: 1, damping: 0.38).step(&value, &speed, toward: target, agility: Self.agility, dt: dt)
        // Close to the edge there is no room for it beside a notch.
        let room = min(max((pose.y - 15) / 60, 0), 1)
        (trail, splay, bow) = (value[0] * room, value[1], value[2] * room)
        beans = CGPoint(x: value[3], y: value[4])
        press = value[5]
    }

    private func soft(_ x: Double) -> Double { x / (1 + x * x).squareRoot() }
}
