import CoreGraphics
import simd

/// A cat in space, for when all of it shows: x to the right, y up, z towards
/// you, with the floor at 0. Seen from a little above.
enum Space {
    static let tilt = 0.3
    static let toViewer = SIMD3(0, sin(tilt), cos(tilt))

    /// Where that is in a picture, with y down.
    static func flat(_ p: SIMD3<Double>) -> SIMD2<Double> { SIMD2(p.x, p.z * sin(tilt) - p.y * cos(tilt)) }
    /// The way something points: 0 is at you, and it turns to its left.
    static func ahead(_ turn: Double, _ rise: Double = 0) -> SIMD3<Double> { SIMD3(sin(turn) * cos(rise), sin(rise), cos(turn) * cos(rise)) }
    static func aside(_ turn: Double) -> SIMD3<Double> { SIMD3(cos(turn), 0, -sin(turn)) }
    static func up(_ y: Double) -> SIMD3<Double> { SIMD3(0, y, 0) }
    static func dot(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { (a * b).sum() }
    static func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
    static func mix(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ t: Double) -> SIMD3<Double> { a + (b - a) * t }
    static func smooth(_ x: Double) -> Double {
        let t = min(max(x, 0), 1)
        return t * t * (3 - 2 * t)
    }
}

/// Everything about how a whole cat sits, stands or lies.
enum Joint: Int, CaseIterable {
    /// The middle of the back, over the floor.
    case x, y, z
    /// Where the hips point, how steeply the back rises from them, and how much more it does further on.
    case turn, rise, arch
    /// How far the back curls sideways, all in all.
    case bend
    case length, hips, belly, shoulders
    /// Less than 1 is squashed by its own weight.
    case flat
    case thigh, thighApart, thighAhead, thighUp

    case headAhead, headUp, headAside
    /// Next to the shoulders.
    case look, nod, tilt
    /// Its chin lies on something.
    case rest
    case gazeX, gazeY, pupil, leftEye, rightEye
    /// 1 is up, below 0 is back.
    case ears
    case smile, yawn, curl, tongue

    case tailTurn, tailBend, tailRise, tailArch, tail, tailRoot, swish, puff

    /// Where each foot belongs: ahead of its shoulder or hip, out to the side, and up.
    case leftX, leftOut, leftUp, rightX, rightOut, rightUp
    case hindLeftX, hindLeftOut, hindLeftUp, hindRightX, hindRightOut, hindRightUp
    case leftShoulder, rightShoulder, knead
    /// How deep it breathes, and how often.
    case breath, pace

    /// From here on it is yes or no: the arms are in front of the cat, and over its face; so is the tail;
    /// the feet go wherever the body does.
    case armsUp, armsOver, tailOver, isLoose

    var isSwitch: Bool { rawValue >= Joint.armsUp.rawValue }
    static let feet: [Joint] = [.leftX, .rightX, .hindLeftX, .hindRightX]
}

struct Posture {
    private(set) var values: [Double]

    init(_ joints: [Joint: Double]) {
        values = Array(repeating: 0, count: Joint.allCases.count)
        for (joint, value) in joints { values[joint.rawValue] = value }
    }

    subscript(_ joint: Joint) -> Double {
        get { values[joint.rawValue] }
        set { values[joint.rawValue] = newValue }
    }
    subscript(_ i: Int) -> Double {
        get { values[i] }
        set { values[i] = newValue }
    }
}

/// Bones, out of a handful of numbers. Everything else hangs on the back.
struct Skeleton {
    static let joints = 6
    /// From the hips to the shoulders.
    let spine: [SIMD3<Double>]
    /// Where the shoulders point.
    let chest: Double
    let head: SIMD3<Double>
    /// Left and right.
    let shoulders: [SIMD3<Double>], hips: [SIMD3<Double>], thighs: [SIMD3<Double>]
    private let pose: Posture
    /// Where it is in a breath.
    private let breathing: Double

    init(_ q: Posture, breathing: Double) {
        let n = Self.joints, step = q[.length] / Double(n)
        var nodes = [SIMD3<Double>.zero]
        for i in 0..<n {
            let along = (Double(i) + 0.5) / Double(n)
            nodes.append(nodes[i] + Space.ahead(q[.turn] + q[.bend] * along, q[.rise] + q[.arch] * along) * step)
        }
        let middle = nodes[n / 2], base = SIMD3(q[.x] - middle.x, q[.y], q[.z] - middle.z)
        spine = nodes.map { $0 + base }
        chest = q[.turn] + q[.bend]
        pose = q
        self.breathing = breathing
        let front = Self.point(on: spine, at: 0.86), side = Space.aside(chest), hipSide = Space.aside(q[.turn])
        head = spine[n] + Space.ahead(chest) * q[.headAhead] + side * q[.headAside] + Space.up(q[.headUp])
        let low = -q[.shoulders] * 0.15, wide = q[.shoulders] * 0.5
        shoulders = [front - side * wide + Space.up(low + q[.leftShoulder]), front + side * wide + Space.up(low + q[.rightShoulder])]
        let hip = spine[0] - Space.up(q[.hips] * 0.1), apart = hipSide * (q[.hips] * 0.55)
        hips = [hip - apart, hip + apart]
        let thigh = spine[0] + Space.ahead(q[.turn]) * q[.thighAhead] + Space.up(q[.thighUp]), out = hipSide * q[.thighApart]
        thighs = [thigh - out, thigh + out]
    }

    private static func point(on spine: [SIMD3<Double>], at s: Double) -> SIMD3<Double> {
        let k = min(max(s, 0), 1) * Double(joints), i = min(Int(k), joints - 1)
        return Space.mix(spine[i], spine[i + 1], k - Double(i))
    }

    /// From 0 at the hips to 1 at the shoulders.
    func back(_ s: Double) -> SIMD3<Double> { Self.point(on: spine, at: s) }

    /// How thick it is there. A breath runs along it.
    func radius(_ s: Double) -> Double {
        let hips = (1 - s) * (1 - 2 * s) * pose[.hips], belly = 4 * s * (1 - s) * pose[.belly], front = s * (2 * s - 1) * pose[.shoulders]
        let air = pose[.breath] * (1 - 0.5 * abs(s - 0.55)) * (0.5 + 0.5 * sin(breathing - s * 1.2))
        return (hips + belly + front) * (1 + air)
    }

    /// Where a foot would like to be: front left, front right, hind left, hind right.
    func home(_ i: Int) -> SIMD3<Double> {
        let isFront = i < 2, turn = isFront ? chest : pose[.turn], first = Joint.feet[i].rawValue
        let from = isFront ? back(0.86) : spine[0]
        let p = from + Space.ahead(turn) * pose[first] + Space.aside(turn) * (pose[first + 1] * (i % 2 == 1 ? 1 : -1))
        return SIMD3(p.x, pose[first + 2], p.z)
    }

    /// A point on the fur: how far along the back, and how far around it, from the top to its left.
    func fur(_ s: Double, _ around: Double) -> (point: SIMD3<Double>, faces: Double) {
        let center = back(s), rise = pose[.rise] + pose[.arch] * s, turn = pose[.turn] + pose[.bend] * s, r = radius(min(max(s, 0), 1))
        let up = SIMD3(-sin(rise) * sin(turn), cos(rise), -sin(rise) * cos(turn))
        let over = s < 0 ? s * pose[.length] : s > 1 ? (s - 1) * pose[.length] : 0
        let shrink = over == 0 ? 1 : max(1 - (over / r) * (over / r), 0).squareRoot()
        let out = up * cos(around) + Space.aside(turn) * sin(around)
        var p = center + out * (r * shrink) + Space.ahead(turn, rise) * over
        p.y = center.y + (p.y - center.y) * pose[.flat]
        return (p, Space.dot(out, Space.toViewer))
    }
}
