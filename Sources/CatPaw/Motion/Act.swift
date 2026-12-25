import Foundation

/// Anything the cat can come out to do.
enum Act: Hashable {
    case move(Move)
    case face(FaceMood)
    case tail, treat, laser

    /// What it does of its own accord, for the menu.
    static let tricks: [Act] = Move.allCases.map(Act.move) + [.face(.curious), .tail]

    /// For the command line: a move, `peekaboo`, `tail`, `treat` or `laser`.
    static let names = Move.allCases.map(\.rawValue) + ["peekaboo", "tail", "treat", "laser"]

    init?(name: String) {
        switch name {
        case "peekaboo": self = .face(.curious)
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
        case .face: "Peekaboo"
        case .tail: "Swish Tail"
        case .treat: "Give a Treat"
        case .laser: "Laser Pointer"
        }
    }

    /// Half the width of a hiding place that hides all of it.
    var halfWidth: CGFloat? {
        switch self {
        case .face: FaceArtist.halfWidth + 6
        case .tail: TailPlayer.halfWidth
        default: nil
        }
    }

    /// What usually comes of it.
    static func sequel(to happening: Happening) -> Act? {
        switch happening {
        case .treat: .face(.happy)
        case .tailPull: .face(.grumpy)
        case .petted, .highFive, .noseBoop: nil
        }
    }

    /// Answers a double-click, never the same way twice in a row.
    static func reaction(after last: Act?, from pool: [Move], isCalm: Bool, using rng: inout some RandomNumberGenerator) -> Act {
        let roll = Double.random(in: 0..<1, using: &rng)
        if roll < 0.16, last != .face(.curious) { return .face(.curious) }
        if roll > 0.93, last != .tail, !isCalm { return .tail }
        return .move(.reaction(after: last?.asMove, from: pool, using: &rng))
    }

    /// Something to do unprompted.
    static func idle(after last: Act?, from pool: [Move], isCalm: Bool, using rng: inout some RandomNumberGenerator) -> Act? {
        let acts = Move.idle.filter(pool.contains).map(Act.move) + [.face(.curious)] + (isCalm ? [] : [.tail])
        return acts.filter { $0 != last }.randomElement(using: &rng)
    }

    private var asMove: Move? { if case let .move(move) = self { move } else { nil } }

    func visitor(from edge: Edge, temperament: Temperament, using rng: inout some RandomNumberGenerator) -> any Visitor {
        switch self {
        case let .move(move): PerformancePlayer(Choreography.perform(move, using: &rng), temperament: temperament)
        case let .face(mood): FacePlayer(mood, edge: edge, temperament: temperament, using: &rng)
        case .tail: TailPlayer(temperament: temperament, using: &rng)
        case .treat: TreatPlayer(edge: edge, temperament: temperament, using: &rng)
        case .laser: LaserPlayer(temperament: temperament, using: &rng)
        }
    }
}
