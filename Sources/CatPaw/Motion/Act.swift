import Foundation

/// Anything the cat can come out to do.
enum Act: Hashable {
    case move(Move)
    case face(FaceMood)
    case tail, treat, laser, yarn
    case hunt, wash
    case gift(Gift)

    /// What it does of its own accord, for the menu.
    static let tricks: [Act] = Move.allCases.map(Act.move) + [.hunt, .wash, .face(.curious), .face(.sleepy), .face(.sneezy), .tail]
    static let toys: [Act] = [.treat, .yarn, .laser]

    /// For the command line: a move, or one of the others.
    static let names = Move.allCases.map(\.rawValue) + ["hunt", "wash", "peekaboo", "yawn", "sneeze", "tail", "treat", "yarn", "laser", "gift"]

    init?(name: String) {
        switch name {
        case "peekaboo": self = .face(.curious)
        case "yawn": self = .face(.sleepy)
        case "sneeze": self = .face(.sneezy)
        case "hunt": self = .hunt
        case "wash": self = .wash
        case "gift": self = .gift(.allCases.randomElement()!)
        case "yarn": self = .yarn
        case "tail": self = .tail
        case "treat": self = .treat
        case "laser": self = .laser
        default:
            guard let move = Move(rawValue: name) else { return nil }
            self = .move(move)
        }
    }

    var title: String {
        switch self {
        case let .move(move): move.title
        case .face(.sleepy): "Big Yawn"
        case .face(.sneezy): "Sneeze"
        case .hunt: "Sneak Attack"
        case .wash: "Wash Up"
        case .face: "Peekaboo"
        case .tail: "Swish Tail"
        case .treat: "Give a Treat"
        case .yarn: "Ball of Yarn"
        case .laser: "Laser Pointer"
        case let .gift(gift): gift.title
        }
    }

    /// Half the width of a hiding place that hides all of it.
    var halfWidth: CGFloat? {
        switch self {
        case .face, .hunt: FaceArtist.halfWidth + 6
        case .wash: FaceArtist.halfWidth + 12    // and an elbow
        case .tail: TailPlayer.halfWidth
        case .yarn: Yarn.halfWidth
        default: nil
        }
    }

    /// What usually comes of it.
    static func sequel(to happening: Happening) -> Act? {
        switch happening {
        case .treat: .face(.happy)
        case .tailPull: .face(.grumpy)
        case .petted, .highFive, .noseBoop, .yarn, .gift: nil
        }
    }

    /// Answers a double-click, never the same way twice in a row.
    static func reaction(after last: Act?, from pool: [Move], isCalm: Bool, using rng: inout some RandomNumberGenerator) -> Act {
        let roll = Double.random(in: 0..<1, using: &rng)
        // A cat that can't get at you would rather look at you.
        let isOutOfReach = !isCalm && !pool.contains(where: \.isAtCursor)
        if roll < (isOutOfReach ? 0.4 : 0.16), last != .face(.curious) { return .face(.curious) }
        if (0.84...0.93).contains(roll), last != .hunt, !isCalm, !isOutOfReach { return .hunt }
        if roll > 0.93, last != .tail, !isCalm { return .tail }
        return .move(.reaction(after: last?.asMove, from: pool, using: &rng))
    }

    /// Something to do unprompted.
    static func idle(after last: Act?, from pool: [Move], isCalm: Bool, using rng: inout some RandomNumberGenerator) -> Act? {
        let acts = Move.idle.filter(pool.contains).map(Act.move) + [.face(.curious)] + (isCalm ? [] : [.tail, .wash, .face(.sneezy)])
        return acts.filter { $0 != last }.randomElement(using: &rng)
    }

    /// Late at night a face that just wants a look turns out to be tired.
    func at(hour: Int) -> Act {
        self == .face(.curious) && (hour >= 23 || hour < 5) ? .face(.sleepy) : self
    }

    private var asMove: Move? { if case let .move(move) = self { move } else { nil } }

    /// `room` is the screen in the perch's frame, and `cursor` where the mouse is in it.
    func visitor(from edge: Edge, in room: CGRect, toward cursor: CGPoint, temperament: Temperament, using rng: inout some RandomNumberGenerator) -> any Visitor {
        switch self {
        case let .move(move): PerformancePlayer(Choreography.perform(move, using: &rng), temperament: temperament)
        case let .face(mood): FacePlayer(mood, edge: edge, temperament: temperament, using: &rng)
        case .tail: TailPlayer(temperament: temperament, using: &rng)
        case .hunt: HuntPlayer(edge: edge, temperament: temperament, using: &rng)
        case .wash: WashPlayer(edge: edge, temperament: temperament, using: &rng)
        case .treat: TreatPlayer(edge: edge, temperament: temperament, using: &rng)
        case .yarn: YarnPlayer(room: room, toward: cursor, temperament: temperament, using: &rng)
        case .laser: LaserPlayer(temperament: temperament, using: &rng)
        case let .gift(gift): GiftPlayer(gift, edge: edge, temperament: temperament, using: &rng)
        }
    }
}
