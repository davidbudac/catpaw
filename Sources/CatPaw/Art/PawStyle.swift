import CoreGraphics

/// Different drawings of the paw. Unless one is picked in Settings, the cat
/// wears a random one on each visit.
enum PawStyle: String, CaseIterable, Identifiable {
    case chubby, jelly, mochi, fluffy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chubby: "Chubby"
        case .jelly: "Jelly Beans"
        case .mochi: "Mochi"
        case .fluffy: "Fluffy"
        }
    }

    /// Lengths in paw units, angles in radians.
    struct Metrics {
        /// Half the palm's width, how far it extends toward the wrist, and how
        /// square its shoulders are.
        var palm: CGFloat = 39
        var palmTop: CGFloat = 32
        var cheek: CGFloat = 0.62

        var toe = CGSize(width: 31, height: 32)
        var innerAngle: CGFloat = 0.35
        var outerAngle: CGFloat = 1.03
        var innerDistance: CGFloat = 32
        var outerDistance: CGFloat = 31.5

        var bean = CGSize(width: 14.5, height: 16.5)
        /// How far beans sit toward the tip of the toe.
        var beanShift: CGFloat = 1.5
        var padScale: CGFloat = 1.12
        var padShift: CGFloat = -1

        /// Half the arm's width at the wrist, and what it gains toward the
        /// shoulder and into the palm.
        var wrist: CGFloat = 23
        var shoulderGain: CGFloat = 8
        var palmGain: CGFloat = 12

        /// How far a claw sticks out of its toe.
        var claw: CGFloat = 8.5

        var hasHeartPad = false
        var hasShine = false
        var hasCreases = true
        var hasFluff = false
    }

    var metrics: Metrics {
        var m = Metrics()
        switch self {
        case .chubby:
            break
        case .jelly:
            m.bean = CGSize(width: 16, height: 18)
            m.padScale = 1.18
            m.hasShine = true
            m.hasCreases = false
        case .mochi:
            m.palm = 41
            m.palmTop = 35
            m.cheek = 0.7
            m.toe = CGSize(width: 29, height: 26)
            m.innerAngle = 0.36
            m.outerAngle = 1.07
            m.innerDistance = 31
            m.outerDistance = 33.5
            m.bean = CGSize(width: 11, height: 11.5)
            m.beanShift = 0.5
            m.padScale = 1.02
            m.padShift = -3
            m.wrist = 26
            m.shoulderGain = 5
            m.palmGain = 11
            m.hasHeartPad = true
            m.hasCreases = false
        case .fluffy:
            m.palm = 37
            m.palmTop = 30
            m.padScale = 1.05
            m.wrist = 20
            m.shoulderGain = 12
            m.palmGain = 8
            m.hasHeartPad = true
            m.hasFluff = true
        }
        return m
    }

    /// A random style, never the same one twice in a row.
    static func next(after last: PawStyle?, using rng: inout some RandomNumberGenerator) -> PawStyle {
        allCases.filter { $0 != last }.randomElement(using: &rng) ?? .chubby
    }
}
