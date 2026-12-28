import Foundation

/// The cat's repertoire. `Choreography` turns each case into beats.
enum Move: String, CaseIterable, Identifiable {
    case boop, bap, chase, wave, investigate, peek, toes, knead, stretch, scratch, zoomies, grabby

    var id: String { rawValue }

    var title: String {
        switch self {
        case .boop: "Boop"
        case .bap: "Bap Bap Bap"
        case .chase: "Chase the Cursor"
        case .wave: "Wave Hello"
        case .investigate: "Investigate"
        case .peek: "Shy Peek"
        case .toes: "Just the Toes"
        case .knead: "Make Biscuits"
        case .stretch: "Big Stretch"
        case .scratch: "Scratch the Screen"
        case .zoomies: "Zoomies"
        case .grabby: "Grabby Paws"
        }
    }

    /// How often a double-click provokes this move, relative to the others.
    var reactionWeight: Double {
        switch self {
        case .boop: 22
        case .bap: 22
        case .chase: 14
        case .wave: 14
        case .investigate: 12
        case .peek: 8
        case .toes: 5
        case .knead: 3
        case .stretch: 0
        case .scratch: 6
        case .zoomies: 5
        case .grabby: 8
        }
    }

    /// Whether the move goes for the cursor or stays by the edge.
    var isAtCursor: Bool {
        switch self {
        case .boop, .bap, .chase, .investigate: true
        case .wave, .peek, .toes, .knead, .stretch, .scratch, .zoomies, .grabby: false
        }
    }

    /// Whether the paw enjoys being petted, and waits a moment if the cursor
    /// comes close. Paws at the cursor and mad ones are too busy, and a shy one runs.
    var enjoysCompany: Bool { !isAtCursor && self != .peek && self != .zoomies }

    /// Whether a click on the paw is a high five rather than a nuisance.
    var wantsHighFive: Bool { self == .wave }

    /// Whether it holds the paw up to you, rather than putting it down on the screen.
    var showsBeans: Bool { self == .wave || self == .grabby }

    /// Moves the cat does unprompted, away from the cursor.
    static let idle: [Move] = [.stretch, .knead, .scratch, .toes, .peek, .zoomies]

    /// Small moves that stay by the edge, used when Reduce Motion is on.
    static let calm: [Move] = [.toes, .peek, .wave]

    /// For when the cursor is too far away to bother.
    static let outOfReach = allCases.filter { !$0.isAtCursor }

    /// Picks a weighted reaction, never the same one twice in a row.
    static func reaction(after last: Move?, from pool: [Move] = allCases,
                         using rng: inout some RandomNumberGenerator) -> Move {
        let options = pool.filter { $0 != last && $0.reactionWeight > 0 }
        var roll = Double.random(in: 0..<options.reduce(0) { $0 + $1.reactionWeight }, using: &rng)
        for move in options {
            roll -= move.reactionWeight
            if roll < 0 { return move }
        }
        return options.last ?? .boop
    }
}
