import CoreGraphics

/// Everything that can move on one paw, packed into a SIMD vector so that the
/// spring integrator can treat all channels at once.
///
/// Lengths are in *paw units* (points at size 1×) in the perch's local frame:
/// the origin sits on the screen edge, +y points into the screen, +x runs
/// along the edge.
struct Pose: Equatable {
    var channels: SIMD8<Double>

    init(channels: SIMD8<Double>) { self.channels = channels }

    init(x: Double = 0, y: Double = 0, wrist: Double = 0, bow: Double = 0,
         splay: Double = 0, squash: Double = 1, lift: Double = 0, claws: Double = 0) {
        channels = SIMD8(x, y, wrist, bow, splay, squash, lift, claws)
    }

    /// Centre of the palm.
    var x: Double { get { channels[0] } set { channels[0] = newValue } }
    var y: Double { get { channels[1] } set { channels[1] = newValue } }
    /// Extra rotation of the paw relative to the arm, in radians.
    var wrist: Double { get { channels[2] } set { channels[2] = newValue } }
    /// Sideways bend of the arm; 0 is taut.
    var bow: Double { get { channels[3] } set { channels[3] = newValue } }
    /// Toes: -1 curled in, 1 fanned out.
    var splay: Double { get { channels[4] } set { channels[4] = newValue } }
    /// Length multiplier of the paw; width compensates to preserve area.
    var squash: Double { get { channels[5] } set { channels[5] = newValue } }
    /// Height above the desktop: 0 touches it, 1 hovers.
    var lift: Double { get { channels[6] } set { channels[6] = newValue } }

    /// 0 is sheathed, 1 is out.
    var claws: Double { get { channels[7] } set { channels[7] = newValue } }

    var palm: CGPoint { CGPoint(x: x, y: y) }

    /// Where a paw waits, entirely behind the edge.
    static let hidden = Pose(y: -90, splay: -0.3, lift: 0.3)

    /// Nothing of the paw is visible once the palm is this far behind the edge.
    static let hiddenDepth = -64.0
}
