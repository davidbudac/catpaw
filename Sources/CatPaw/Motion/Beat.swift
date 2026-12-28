import Foundation

/// Where a beat wants the palm to be.
enum Aim: Equatable {
    /// Behind the edge, out of sight.
    case hidden
    /// Loitering near the edge, independent of the cursor.
    case edge(x: Double, depth: Double)
    /// Toward the live cursor: 0 is at the edge, 1 rests the toes on it.
    /// `side` and `short` shift the palm sideways and back toward the edge.
    case cursor(closeness: Double, side: Double = 0, short: Double = 0)
    /// Held out to the cursor, wherever it is, without straying from the edge.
    case toward(depth: Double)
    /// Near the edge, leaning into the hand that strokes it.
    case nuzzle
}

/// One intention within a move: hold these targets for a while and let the
/// springs work out how to get there.
struct Beat: Equatable {
    var hold: Double
    var aim: Aim
    var wrist = 0.0
    var bow = 0.0
    var splay = 0.0
    var squash = 1.0
    var lift = 0.0
    var claws = 0.0
    var spring = Spring.easy
    /// Whether its claws leave marks while it is down.
    var isScratch = false

    /// Whether the paw is pressed down on something it went for.
    var isTap: Bool {
        if case .cursor = aim { lift == 0 } else { false }
    }
}

/// A move in progress for one or two paws, each with its own beats.
struct Performance: Equatable {
    struct Part: Equatable {
        /// Offset of this paw's shoulder along the edge.
        var shoulder = 0.0
        var beats: [Beat]
    }
    var move: Move
    var parts: [Part]
}
