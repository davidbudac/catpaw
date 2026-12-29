import Foundation

/// Writes the beats for each move. All randomness comes from the generator
/// passed in, so a seeded one reproduces a performance exactly.
enum Choreography {
    static func perform(_ move: Move, using rng: inout some RandomNumberGenerator) -> Performance {
        /// Which way the elbow flares and the wrist flicks.
        let side: Double = Bool.random(using: &rng) ? 1 : -1
        let tempo = Double.random(in: 0.9...1.12, using: &rng)

        var parts: [Performance.Part]
        switch move {
        case .boop: parts = [.init(beats: boop(side))]
        case .bap: parts = [.init(beats: bap(side, count: .random(in: 2...4, using: &rng), using: &rng))]
        case .chase: parts = [.init(beats: chase(side, using: &rng))]
        case .wave: parts = [.init(beats: wave(side, count: .random(in: 3...4, using: &rng)))]
        case .investigate: parts = [.init(beats: investigate(side))]
        case .peek: parts = [.init(beats: peek(side))]
        case .toes: parts = [.init(beats: toes(side))]
        case .stretch: parts = [.init(beats: stretch(side))]
        case .knead: parts = knead(side)
        case .scratch: parts = scratch(side)
        case .zoomies: parts = zoomies(side, using: &rng)
        case .grabby: parts = grabby(side)
        }
        for part in parts.indices {
            for beat in parts[part].beats.indices { parts[part].beats[beat].hold *= tempo }
        }
        return Performance(move: move, parts: parts)
    }

    /// Interrupted: curl up and get out of the way.
    static let flinch: [Beat] = [
        Beat(hold: 0.4, aim: .hidden, splay: -1, squash: 0.9, lift: 0.8,
             spring: Spring(response: 0.2, damping: 0.9)),
    ]

    // MARK: Whims

    static func perform(_ move: Move, hasWhims: Bool, using rng: inout some RandomNumberGenerator) -> Performance {
        let performance = perform(move, using: &rng)
        return hasWhims ? whim(performance, using: &rng) : performance
    }

    /// Now and then a trick doesn't go as written.
    static func whim(_ performance: Performance, using rng: inout some RandomNumberGenerator) -> Performance {
        switch Double.random(in: 0..<1, using: &rng) {
        case ..<0.1: distracted(performance, using: &rng)
        case ..<0.2: encore(performance)
        default: performance
        }
    }

    /// Stops halfway: what was that? Goes to look, and forgets why it came.
    static func distracted(_ performance: Performance, using rng: inout some RandomNumberGenerator) -> Performance {
        guard performance.move.isAtCursor, performance.parts.count == 1, let last = performance.parts[0].beats.last else { return performance }
        let s: Double = last.bow < 0 ? -1 : 1, k: Double = Bool.random(using: &rng) ? 1 : -1
        var performance = performance
        let beats = performance.parts[0].beats
        performance.parts[0].beats = beats.prefix(.random(in: 2..<beats.count - 1, using: &rng)) + [
            Beat(hold: 0.6, aim: .cursor(closeness: 0.85, short: 28), bow: 0.4 * s, splay: 1.2, squash: 1.04, lift: 1.2, spring: .brisk),
            Beat(hold: 0.8, aim: .edge(x: 84 * k, depth: 92), wrist: 0.4 * k, bow: 0.4 * k, splay: 0.7, lift: 0.8),
            Beat(hold: 0.5, aim: .edge(x: 66 * k, depth: 62), wrist: 0.15 * k, bow: 0.5 * k, splay: -0.2, lift: 0.4, spring: .lazy),
            Beat(hold: 0.5, aim: .hidden, bow: 0.5 * k, splay: -0.3, lift: 0.3, spring: .lazy),
        ]
        return performance
    }

    /// Leaves, and comes straight back out. And another thing!
    static func encore(_ performance: Performance) -> Performance {
        guard [.boop, .bap, .wave].contains(performance.move), let last = performance.parts[0].beats.last else { return performance }
        let s: Double = last.bow < 0 ? -1 : 1
        var performance = performance
        performance.parts[0].beats.append(Beat(hold: 0.6, aim: .hidden, splay: -0.3, lift: 0.4))
        performance.parts[0].beats += performance.move == .wave ? wave(s, count: 1) : [
            Beat(hold: 0.3, aim: .cursor(closeness: 0.95, short: 22), wrist: -0.24 * s, bow: 0.5 * s, splay: 0.7, lift: 1.1, spring: .brisk),
            Beat(hold: 0.16, aim: .cursor(closeness: 1), wrist: 0.06 * s, bow: 0.3 * s, squash: 0.84, spring: .quick),
            leave(s),
        ]
        return performance
    }

    // MARK: Being touched

    /// Melts under your hand, slowly working its toes. Repeats while stroked.
    static func bask(_ s: Double) -> [Beat] {
        let melt = Spring(response: 0.6, damping: 0.95)
        return [
            Beat(hold: 0.55, aim: .nuzzle, wrist: 0.07 * s, bow: 0.4 * s, splay: 1, squash: 1.05, lift: 0.25, spring: melt),
            Beat(hold: 0.55, aim: .nuzzle, wrist: -0.05 * s, bow: 0.25 * s, splay: 0, squash: 0.96, spring: melt),
        ]
    }

    /// The petting stopped: wait for more, then wander off.
    static func contented(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.6, aim: .edge(x: 0, depth: 78), bow: 0.3 * s, splay: 0.9, lift: 0.2, spring: .lazy),
            Beat(hold: 0.5, aim: .hidden, bow: 0.5 * s, splay: -0.3, lift: 0.3, spring: .lazy),
        ]
    }

    /// Winds up and claps its palm onto the spot that was clicked.
    static func highFive(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.17, aim: .cursor(closeness: 1, short: 6), wrist: -0.1 * s, bow: 0.5 * s, splay: 1,
                 squash: 1.05, lift: 1.3, spring: .brisk),
            Beat(hold: 0.14, aim: .cursor(closeness: 1, short: -Reach.toes), bow: 0.2 * s, splay: 1.2,
                 squash: 0.84, lift: 0, spring: .quick),
            Beat(hold: 0.26, aim: .cursor(closeness: 1, short: -Reach.toes), bow: 0.2 * s, splay: 1,
                 squash: 0.95, lift: 0),
            Beat(hold: 0.34, aim: .edge(x: 0, depth: 78), bow: 0.3 * s, splay: 0.9, lift: 0.6),
            leave(s),
        ]
    }

    /// That was one poke too many.
    static func swat(_ s: Double) -> [Beat] {
        var beats = [
            Beat(hold: 0.2, aim: .cursor(closeness: 1, side: 26 * s, short: 18), wrist: 0.35 * s, bow: 0.6 * s,
                 splay: 1.2, lift: 1.3, claws: 1, spring: .brisk),
        ]
        for tap in 0..<3 {
            let k = tap.isMultiple(of: 2) ? s : -s
            beats.append(Beat(hold: 0.09, aim: .cursor(closeness: 1, side: -10 * k), wrist: -0.25 * k, bow: 0.3 * s,
                              squash: 0.84, lift: 0, claws: 1, spring: Spring(response: 0.11, damping: 0.8)))
            beats.append(Beat(hold: 0.1, aim: .cursor(closeness: 1, side: -22 * k, short: 14), wrist: -0.35 * k,
                              bow: 0.5 * s, splay: 0.8, lift: 1, claws: 1, spring: Spring(response: 0.13, damping: 0.78)))
        }
        return beats + flinch
    }

    // MARK: Moves at the cursor

    /// Sneaks up, hesitates with a raised paw, then one soft tap.
    private static func boop(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.26, aim: .edge(x: 0, depth: 34), bow: 0.3 * s, splay: -0.3, lift: 0.4),
            Beat(hold: 0.50, aim: .cursor(closeness: 0.9, short: 16), wrist: -0.14 * s, bow: 0.55 * s,
                 splay: 0.2, lift: 0.9),
            Beat(hold: 0.34, aim: .cursor(closeness: 0.95, short: 20), wrist: -0.24 * s, bow: 0.7 * s,
                 splay: 0.7, lift: 1.15, spring: .brisk),
            Beat(hold: 0.20, aim: .cursor(closeness: 1), wrist: 0.06 * s, bow: 0.3 * s,
                 splay: 0.35, squash: 0.86, lift: 0, spring: .quick),
            Beat(hold: 0.30, aim: .cursor(closeness: 1), bow: 0.35 * s, splay: -0.1, squash: 0.95, lift: 0),
            Beat(hold: 0.20, aim: .cursor(closeness: 0.9, short: 14), wrist: -0.1 * s, bow: 0.6 * s,
                 splay: -0.2, lift: 0.6, spring: .brisk),
            leave(s),
        ]
    }

    /// Bats at the cursor like it is a toy, from alternating sides.
    private static func bap(_ s: Double, count: Int, using rng: inout some RandomNumberGenerator) -> [Beat] {
        // Left, right, left, and never quite the same spot twice. Close enough
        // that the paw still covers the cursor, far enough apart for two prints.
        let spots = (0..<count).map { tap in
            (side: (tap.isMultiple(of: 2) ? s : -s) * Double.random(in: 27...35, using: &rng), short: Double.random(in: -5...7, using: &rng))
        }
        /// Held up, outside of where it comes down next.
        func windUp(_ spot: (side: Double, short: Double), hold: Double, spring: Spring) -> Beat {
            let k: Double = spot.side < 0 ? -1 : 1
            return Beat(hold: hold, aim: .cursor(closeness: 0.97, side: spot.side + 12 * k, short: spot.short + 22), wrist: 0.32 * k,
                        bow: 0.5 * s, splay: 0.6, squash: 1.04, lift: 1.2, spring: spring)
        }
        func tap(_ spot: (side: Double, short: Double), hold: Double) -> Beat {
            Beat(hold: hold, aim: .cursor(closeness: 1, side: spot.side, short: spot.short), wrist: spot.side < 0 ? -0.1 : 0.1,
                 bow: 0.3 * s, splay: -0.1, squash: 0.84, lift: 0, spring: Spring(response: 0.12, damping: 0.8))
        }

        var beats = [Beat(hold: 0.16, aim: .edge(x: 0, depth: 34), bow: 0.3 * s, lift: 0.5, spring: .brisk)]
        for (i, spot) in spots.enumerated() {
            beats.append(i == 0 ? windUp(spot, hold: 0.4, spring: Spring(response: 0.32, damping: 0.82))
                                : windUp(spot, hold: 0.19, spring: .quick))
            beats.append(tap(spot, hold: 0.115))
        }
        // The last one stays down for a moment.
        if let last = spots.last {
            var rest = tap(last, hold: 0.35)
            rest.splay = 0.2
            rest.squash = 0.93
            beats.append(rest)
        }
        beats.append(leave(s))
        return beats
    }

    /// Follows the cursor around for a few seconds, taking swipes at it.
    private static func chase(_ s: Double, using rng: inout some RandomNumberGenerator) -> [Beat] {
        var beats = [Beat(hold: 0.24, aim: .edge(x: 0, depth: 40), bow: 0.4 * s, lift: 0.5)]
        let stalk = Spring(response: 0.30, damping: 0.72)
        var k = s
        for _ in 0..<Int.random(in: 4...6, using: &rng) {
            let pause = Double.random(in: 0.28...0.6, using: &rng)
            beats.append(Beat(hold: pause, aim: .cursor(closeness: 0.96, side: 12 * k, short: 12),
                              wrist: 0.2 * k, bow: 0.45 * s, splay: 0.45, lift: 0.95, spring: stalk))
            beats.append(Beat(hold: 0.17, aim: .cursor(closeness: 1, side: -6 * k), wrist: -0.2 * k,
                              bow: 0.3 * s, splay: -0.1, squash: 0.88, lift: 0, spring: .quick))
            k = -k
        }
        beats.append(Beat(hold: 0.5, aim: .cursor(closeness: 1), bow: 0.3 * s, squash: 0.92, spring: .quick))
        beats.append(leave(s))
        return beats
    }

    /// Creeps over, sniffs around with its toes, loses interest.
    private static func investigate(_ s: Double) -> [Beat] {
        let creep = Spring(response: 0.55, damping: 0.92)
        return [
            Beat(hold: 0.42, aim: .edge(x: 0, depth: 38), bow: 0.6 * s, splay: -0.3, lift: 0.3),
            Beat(hold: 0.50, aim: .cursor(closeness: 0.5), wrist: 0.12 * s, bow: 0.9 * s, splay: 0.1,
                 lift: 0.3, spring: creep),
            Beat(hold: 0.45, aim: .cursor(closeness: 0.88), wrist: -0.12 * s, bow: 0.8 * s,
                 splay: -0.2, lift: 0.5, spring: creep),
            Beat(hold: 0.24, aim: .cursor(closeness: 0.96, side: 10 * s), wrist: 0.18 * s, bow: 0.7 * s,
                 splay: 0.7, lift: 0.2),
            Beat(hold: 0.24, aim: .cursor(closeness: 0.98, side: -10 * s), wrist: -0.18 * s, bow: 0.7 * s,
                 splay: -0.4, lift: 0.1),
            Beat(hold: 0.26, aim: .cursor(closeness: 1), wrist: 0.1 * s, bow: 0.6 * s, splay: 0.8),
            Beat(hold: 0.36, aim: .cursor(closeness: 1), bow: 0.6 * s, splay: -0.4, squash: 0.94),
            Beat(hold: 0.40, aim: .cursor(closeness: 0.45), wrist: 0.1 * s, bow: 0.9 * s, lift: 0.3,
                 spring: creep),
            Beat(hold: 0.5, aim: .hidden, bow: 0.5 * s, splay: -0.3, lift: 0.3, spring: .lazy),
        ]
    }

    /// Finds something to eat, makes sure of it, and takes it home.
    static func fetch(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.55, aim: .edge(x: 0, depth: 30), splay: -0.2, lift: 0.3),
            Beat(hold: 0.45, aim: .cursor(closeness: 0.7), wrist: 0.14 * s, bow: 0.7 * s, splay: 0.2, lift: 0.8),
            Beat(hold: 0.42, aim: .cursor(closeness: 0.96, short: 22), wrist: -0.2 * s, bow: 0.6 * s, splay: 0.8, lift: 1.1),
            Beat(hold: 0.13, aim: .cursor(closeness: 1), bow: 0.4 * s, squash: 0.88, spring: .quick),
            Beat(hold: 0.28, aim: .cursor(closeness: 1, short: 18), wrist: 0.16 * s, bow: 0.5 * s, splay: 0.7, lift: 0.9,
                 spring: .brisk),
            Beat(hold: 0.36, aim: .cursor(closeness: 1, short: 9), bow: 0.4 * s, splay: -0.4, squash: 0.93, spring: .quick),
            Beat(hold: 0.42, aim: .cursor(closeness: 0.6), bow: 0.6 * s, splay: -0.9, lift: 0.05),
            Beat(hold: 0.5, aim: .hidden, bow: 0.5 * s, splay: -0.9, lift: 0.05, spring: Spring(response: 0.5, damping: 0.95)),
        ]
    }
    /// The beat on which `fetch` starts to pull.
    static let fetchPull = 6

    /// A long chase after something that can't be caught.
    static func pounce(_ s: Double, times: Int, using rng: inout some RandomNumberGenerator) -> [Beat] {
        var beats = [Beat(hold: 0.3, aim: .edge(x: 0, depth: 44), bow: 0.4 * s, splay: 0.3, lift: 0.6)]
        var k = s
        for i in 0..<times {
            // Sits and stares now and then, then goes for a flurry.
            let pause = i % 5 == 4 ? Double.random(in: 0.7...1.1, using: &rng) : .random(in: 0.18...0.5, using: &rng)
            beats.append(Beat(hold: pause, aim: .cursor(closeness: 0.96, side: 14 * k, short: 16), wrist: 0.22 * k,
                              bow: 0.45 * s, splay: 0.6, lift: 1, spring: Spring(response: 0.26, damping: 0.7)))
            beats.append(Beat(hold: 0.16, aim: .cursor(closeness: 1, side: -5 * k), wrist: -0.2 * k, bow: 0.3 * s,
                              splay: 0.1, squash: 0.86, spring: .quick))
            k = -k
        }
        // Lifts the paw to look: where did it go?
        beats.append(Beat(hold: 0.7, aim: .cursor(closeness: 0.95, short: 26), wrist: 0.25 * s, bow: 0.5 * s, splay: 0.8, lift: 1.1))
        beats.append(leave(s))
        return beats
    }

    /// All at once, after a lot of preparation.
    static func ambushed(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.2, aim: .cursor(closeness: 1, short: 26), wrist: 0.2 * s, bow: 0.3 * s, splay: 1.1, lift: 1.4, claws: 0.8,
                 spring: Spring(response: 0.2, damping: 0.85)),
            Beat(hold: 0.26, aim: .cursor(closeness: 1), bow: 0.2 * s, splay: 0.9, squash: 0.8, claws: 0.8, spring: .quick),
            // Got it! Got it?
            Beat(hold: 0.3, aim: .cursor(closeness: 1, short: 8), wrist: -0.12 * s, bow: 0.4 * s, splay: -0.9, squash: 0.92, lift: 0.05, claws: 1,
                 spring: .brisk),
            Beat(hold: 0.65, aim: .cursor(closeness: 0.95, short: 24), wrist: 0.28 * s, bow: 0.6 * s, splay: 0.8, lift: 1.1),
            leave(s),
        ]
    }

    /// Finds a tail, watches it, bats at the tip. Then it is gone, and pats
    /// where it was.
    static func batTail(_ s: Double) -> [Beat] {
        func watch(_ hold: Double, _ k: Double) -> Beat {
            Beat(hold: hold, aim: .cursor(closeness: 0.95, side: 14 * k, short: 38), wrist: 0.25 * k, bow: 0.5 * s, splay: 0.6, lift: 1.1,
                 spring: Spring(response: 0.3, damping: 0.75))
        }
        let tap = Beat(hold: 0.18, aim: .cursor(closeness: 1), bow: 0.3 * s, squash: 0.86, spring: .quick)
        return [
            Beat(hold: 1.3, aim: .hidden),
            Beat(hold: 0.5, aim: .edge(x: 8 * s, depth: 46), wrist: -0.2 * s, bow: 0.4 * s, splay: 0.3, lift: 0.4),
            watch(0.5, s), watch(0.4, -s), tap,
            // Leaning over the tail: there is only so much room where they come out.
            watch(0.55, -s), tap,
            watch(0.4, -s), tap,
            // Where did it go?
            watch(0.45, s), tap, watch(0.2, -s), tap,
            Beat(hold: 0.8, aim: .cursor(closeness: 0.9, short: 26), wrist: 0.4 * s, bow: 0.5 * s, splay: 1, lift: 1.1),
            leave(s),
        ]
    }
    /// The beat on which `batTail` finds nothing left to bat at.
    static let tailLost = 9

    // MARK: Washing. These repeat until the paw has something else to do.

    static let wipe = [Beat(hold: 1, aim: .cursor(closeness: 1), wrist: 0, splay: -0.3, lift: 0.25, spring: .brisk)]
    static let withdraw = [Beat(hold: 0.5, aim: .hidden, splay: -0.3, lift: 0.4, spring: Spring(response: 0.5, damping: 0.95))]

    // MARK: Gifts

    /// Pushes something out and leaves it there. Comes back for a look, then
    /// takes it home again.
    static func offer(_ s: Double) -> [Beat] {
        [
            Beat(hold: 1.0, aim: .edge(x: 0, depth: 112), wrist: 0.06 * s, bow: 0.5 * s, splay: -0.6, lift: 0.05,
                 spring: Spring(response: 0.8, damping: 0.95)),
            Beat(hold: 0.3, aim: .edge(x: 0, depth: 128), bow: 0.3 * s, splay: 0.5, lift: 0.05, spring: .brisk),
            Beat(hold: 2.6, aim: .hidden, bow: 0.5 * s, splay: 0.2, lift: 0.4),
            // Still there?
            Beat(hold: 0.5, aim: .edge(x: 0, depth: -8), wrist: 0.08 * s, splay: 0.6, lift: 0.1, spring: .easy),
            Beat(hold: 0.5, aim: .edge(x: 0, depth: -4), wrist: -0.08 * s, splay: -0.4, lift: 0.1, spring: .easy),
            Beat(hold: 2.2, aim: .hidden, splay: -0.2, lift: 0.1),
            Beat(hold: 0.6, aim: .cursor(closeness: 0.95, short: 20), wrist: -0.16 * s, bow: 0.6 * s, splay: 0.6, lift: 0.9),
            Beat(hold: 0.3, aim: .cursor(closeness: 1, short: 6), bow: 0.4 * s, splay: -0.5, squash: 0.92, spring: .brisk),
            Beat(hold: 0.4, aim: .edge(x: 0, depth: 60), bow: 0.6 * s, splay: -0.8, lift: 0.05),
            Beat(hold: 0.5, aim: .hidden, bow: 0.5 * s, splay: -0.8, lift: 0.05, spring: .lazy),
        ]
    }
    /// The beats on which `offer` lets go, and on which it changes its mind.
    static let offerLetGo = 2, offerTakeBack = 8

    /// Slinks along the edge, curls around something that isn't its own and
    /// hooks it from the far side. Eases it out sideways, then whips it away.
    static func steal(_ s: Double) -> [Beat] {
        let creep = Spring(response: 0.6, damping: 0.95)
        return [
            Beat(hold: 1.1, aim: .hidden),
            // Nobody looking?
            Beat(hold: 0.45, aim: .edge(x: 30 * s, depth: -8), wrist: 0.1 * s, splay: 0.5, lift: 0.1),
            Beat(hold: 0.6, aim: .edge(x: 92 * s, depth: 16), wrist: 0.1 * s, bow: 0.5 * s, splay: -0.4, lift: 0.1, spring: creep),
            Beat(hold: 0.5, aim: .cursor(closeness: 0.72, side: 66 * s), wrist: -0.15 * s, bow: 0.8 * s, splay: -0.2, lift: 0.2, spring: creep),
            Beat(hold: 0.5, aim: .cursor(closeness: 1, side: 50 * s, short: -4), wrist: -0.6 * s, bow: 0.8 * s, splay: 0.3, lift: 0.4, spring: creep),
        ] + hook(s) + [
            // Easy does it, and then not.
            Beat(hold: 0.6, aim: .cursor(closeness: 0.88, side: -16 * s), wrist: -0.4 * s, bow: 0.8 * s, splay: -0.9, squash: 0.94, lift: 0.05, claws: 1,
                 spring: Spring(response: 0.8, damping: 0.95)),
            Beat(hold: 0.4, aim: .edge(x: -46 * s, depth: 58), wrist: -0.3 * s, bow: 0.7 * s, splay: -0.9, squash: 0.94, lift: 0.05, claws: 1,
                 spring: Spring(response: 0.55, damping: 0.95)),
            Beat(hold: 0.4, aim: .hidden, wrist: -0.1 * s, bow: 0.4 * s, splay: -0.9, lift: 0.05, claws: 1, spring: Spring(response: 0.28, damping: 0.95)),
        ]
    }
    /// The beat on which `steal` closes its toes.
    static let stealGrab = 7

    /// Opens wide, comes down with its toes turned in, and closes them.
    private static func hook(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.24, aim: .cursor(closeness: 1, side: 36 * s, short: 8), wrist: -0.5 * s, bow: 0.6 * s, splay: 1.2, lift: 1, claws: 0.4, spring: .brisk),
            Beat(hold: 0.14, aim: .cursor(closeness: 1, side: 24 * s, short: 3), wrist: -0.6 * s, bow: 0.5 * s, splay: 0.9, squash: 0.95, lift: 0.05, claws: 1,
                 spring: .quick),
            Beat(hold: 0.24, aim: .cursor(closeness: 1, side: 24 * s, short: 5), wrist: -0.6 * s, bow: 0.5 * s, splay: -0.8, squash: 0.92, lift: 0.05, claws: 1,
                 spring: .quick),
        ]
    }

    // MARK: Snatching the cursor

    /// Only the toes show, off to one side. Repeats until you come close.
    static func lieInWait(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.9, aim: .edge(x: 40 * s, depth: -12), wrist: 0.08 * s, splay: -0.3, lift: 0.1, spring: .easy),
            Beat(hold: 0.22, aim: .edge(x: 40 * s, depth: -8), wrist: -0.08 * s, splay: 0.6, lift: 0.1, spring: .brisk),
        ]
    }

    /// Goes very still, wiggles, and shoots out to hook the cursor.
    static func stalk(_ s: Double) -> [Beat] {
        [Beat(hold: 0.55, aim: .edge(x: 44 * s, depth: -10), splay: -0.6, lift: 0.1, spring: .easy)]
        + (0..<4).map { i in
            let k: Double = i.isMultiple(of: 2) ? 1 : -1
            return Beat(hold: 0.13, aim: .edge(x: 44 * s + 5 * k, depth: -6), wrist: 0.12 * k, splay: 0.3 * k, lift: 0.1, spring: .quick)
        } + [
            Beat(hold: 0.16, aim: .edge(x: 50 * s, depth: -18), splay: -0.8, squash: 0.92, lift: 0.1, spring: .quick),
            Beat(hold: 0.13, aim: .cursor(closeness: 1, side: 34 * s, short: 6), wrist: -0.5 * s, bow: 0.4 * s, splay: 1.2, squash: 1.08, lift: 0.7,
                 claws: 1, spring: strike),
            Beat(hold: 0.3, aim: .cursor(closeness: 1, side: 24 * s, short: 4), wrist: -0.6 * s, bow: 0.5 * s, splay: -0.6, squash: 0.92, lift: 0.05,
                 claws: 1, spring: strike),
        ]
    }
    private static let strike = Spring(response: 0.13, damping: 0.85)
    /// The beats on which `stalk` commits to it, and closes its toes.
    static let stalkPounce = 6, stalkGrab = 7

    /// Makes off with it, but not all the way.
    static func haul(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.24, aim: .cursor(closeness: 0.85, side: -10 * s), wrist: -0.4 * s, bow: 0.8 * s, splay: -0.9, squash: 0.94, lift: 0.05, claws: 1,
                 spring: Spring(response: 0.3, damping: 0.9)),
            Beat(hold: 0.4, aim: .edge(x: -30 * s, depth: 26), wrist: -0.2 * s, bow: 0.6 * s, splay: -0.9, squash: 0.94, lift: 0.05, claws: 1,
                 spring: Spring(response: 0.34, damping: 0.95)),
            // Had enough. It was never about the cursor.
            Beat(hold: 0.28, aim: .edge(x: -30 * s, depth: 14), splay: 1, lift: 0.4, spring: .brisk),
            leave(s),
        ]
    }
    /// The beat on which `haul` lets go.
    static let haulLetGo = 2

    /// It got away! One last swipe after it.
    static func outpulled(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.2, aim: .cursor(closeness: 0.95, short: 22), wrist: 0.3 * s, bow: 0.4 * s, splay: 1.2, lift: 1, claws: 1, spring: .brisk),
            Beat(hold: 0.3, aim: .edge(x: 0, depth: 60), wrist: -0.1 * s, bow: 0.4 * s, splay: 0.3, lift: 0.4),
            leave(s),
        ]
    }

    /// Who, me? Lets go, shows an empty paw and backs off.
    static func caught(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.5, aim: .edge(x: 6 * s, depth: 74), wrist: 0.12 * s, bow: 0.4 * s, splay: 1.2, squash: 1.04, lift: 0.7, spring: .brisk),
            leave(s),
        ]
    }

    /// You took it! Makes happy little fists and goes.
    static func pleased(_ s: Double) -> [Beat] {
        (0..<4).map { i in
            let k = i.isMultiple(of: 2) ? s : -s
            return Beat(hold: 0.24, aim: .edge(x: 8 * k, depth: 42), wrist: 0.2 * k, bow: 0.3 * k, splay: i.isMultiple(of: 2) ? 1 : -0.7,
                        lift: 0.5, spring: .brisk)
        } + [leave(s)]
    }

    // MARK: Yarn. These repeat until the game changes.

    /// Keeps an eye on something out of reach.
    static func lurk(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.6, aim: .edge(x: 8 * s, depth: 40), wrist: 0.16 * s, bow: 0.4 * s, splay: 0.4, lift: 0.4),
            Beat(hold: 0.45, aim: .edge(x: -6 * s, depth: 48), wrist: -0.14 * s, bow: 0.3 * s, splay: -0.4, lift: 0.3),
        ]
    }

    /// Goes back into hiding, so that the toy won't see it coming.
    static func ambush(_ s: Double) -> [Beat] {
        [
            Beat(hold: 1.1, aim: .hidden, bow: 0.4 * s, splay: -0.3, lift: 0.4, spring: .easy),
            Beat(hold: 0.7, aim: .edge(x: 0, depth: -8), wrist: 0.1 * s, splay: 0.6, lift: 0.2, spring: .brisk),
        ]
    }

    /// Winds up, whacks it, watches it go.
    static func bat(_ s: Double, using rng: inout some RandomNumberGenerator) -> [Beat] {
        var beats: [Beat] = []
        var k = s
        for _ in 0..<6 {
            beats.append(Beat(hold: .random(in: 0.35...0.95, using: &rng), aim: .cursor(closeness: 0.93, side: 22 * k, short: 26),
                              wrist: 0.3 * k, bow: 0.5 * s, splay: 0.6, lift: 1.1, spring: Spring(response: 0.3, damping: 0.75)))
            beats.append(Beat(hold: 0.18, aim: .cursor(closeness: 1, side: -6 * k), wrist: -0.25 * k, bow: 0.3 * s, splay: 0.1,
                              squash: 0.88, spring: .quick))
            k = -k
        }
        return beats
    }

    /// Hooks the thread with a claw and hauls it in, tug by tug.
    static func reel(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.3, aim: .edge(x: 0, depth: 104), wrist: 0.1 * s, bow: 0.3 * s, splay: 0.7, lift: 0.4, claws: 1, spring: .brisk),
            Beat(hold: 0.42, aim: .edge(x: 0, depth: 26), wrist: -0.1 * s, bow: 0.6 * s, splay: -0.8, lift: 0.05, claws: 1,
                 spring: Spring(response: 0.3, damping: 0.9)),
        ]
    }
    /// The beat on which `reel` pulls.
    static let reelPull = 1

    // MARK: Moves by the edge

    private static func wave(_ s: Double, count: Int) -> [Beat] {
        var beats = [
            Beat(hold: 0.36, aim: .edge(x: 0, depth: 78), bow: 0.4 * s, splay: 0.3, lift: 0.6),
        ]
        let swing = Spring(response: 0.23, damping: 0.62)
        for i in 0..<count * 2 {
            let k = i.isMultiple(of: 2) ? s : -s
            beats.append(Beat(hold: 0.17, aim: .edge(x: 15 * k, depth: 82), wrist: 0.42 * k, bow: 0.25 * k,
                              splay: 0.75, lift: 0.7, spring: swing))
        }
        beats.append(Beat(hold: 0.22, aim: .edge(x: 0, depth: 76), bow: 0.3 * s, splay: 0.9, lift: 0.6))
        beats.append(leave(s))
        return beats
    }

    /// Pokes out, looks both ways, chickens out.
    private static func peek(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.50, aim: .edge(x: 0, depth: 26), splay: -0.4, lift: 0.2, spring: .lazy),
            Beat(hold: 0.38, aim: .edge(x: 14 * s, depth: 46), wrist: 0.2 * s, bow: 0.4 * s, splay: 0.3, lift: 0.2),
            Beat(hold: 0.42, aim: .edge(x: -14 * s, depth: 50), wrist: -0.22 * s, bow: -0.4 * s, splay: 0.1, lift: 0.2),
            Beat(hold: 0.22, aim: .edge(x: 0, depth: 58), splay: 0.8, lift: 0.4, spring: .brisk),
        ] + flinch
    }

    /// Only the toes hook over the edge, wiggling. Did you see it?
    private static func toes(_ s: Double) -> [Beat] {
        [
            Beat(hold: 0.45, aim: .edge(x: 0, depth: -14), splay: -0.2, spring: .lazy),
            Beat(hold: 0.18, aim: .edge(x: 0, depth: -10), wrist: 0.1 * s, splay: 0.7, spring: .brisk),
            Beat(hold: 0.18, aim: .edge(x: 0, depth: -14), wrist: -0.1 * s, splay: -0.4, spring: .brisk),
            Beat(hold: 0.18, aim: .edge(x: 0, depth: -10), wrist: 0.1 * s, splay: 0.7, spring: .brisk),
            Beat(hold: 0.55, aim: .edge(x: 0, depth: -14), splay: -0.1),
            Beat(hold: 0.4, aim: .hidden, splay: -0.4, spring: .easy),
        ]
    }

    /// A long, trembling, thoroughly satisfying stretch.
    private static func stretch(_ s: Double) -> [Beat] {
        let slow = Spring(response: 0.95, damping: 0.95)
        var beats = [
            Beat(hold: 0.8, aim: .edge(x: 0, depth: 50), bow: 0.7 * s, splay: -0.5, lift: 0.1, spring: slow),
            Beat(hold: 0.8, aim: .edge(x: 10 * s, depth: 150), wrist: 0.08 * s, bow: 0.15 * s, splay: 0.4,
                 squash: 1.08, spring: slow),
        ]
        for i in 0..<8 {
            let k: Double = i.isMultiple(of: 2) ? 1 : -1
            beats.append(Beat(hold: 0.07, aim: .edge(x: 12 * s + 1.6 * k, depth: 168), wrist: 0.08 * s,
                              splay: 1.1, squash: 1.12, claws: 1, spring: Spring(response: 0.16, damping: 0.7)))
        }
        beats += [
            Beat(hold: 0.7, aim: .edge(x: 0, depth: 112), bow: 0.6 * s, splay: -0.2, squash: 0.97, spring: slow),
            Beat(hold: 0.9, aim: .hidden, bow: 0.5 * s, splay: -0.3, spring: slow),
        ]
        return beats
    }

    /// Two paws take turns pressing down on an invisible blanket.
    private static func knead(_ s: Double) -> [Performance.Part] {
        let press = Spring(response: 0.36, damping: 0.88)
        let presses = 8
        return [-1.0, 1.0].map { paw in
            var beats = [Beat(hold: 0.5, aim: .edge(x: 0, depth: 56), bow: 0.2 * paw, lift: 0.4)]
            for i in 0..<presses {
                let down = i.isMultiple(of: 2) == (paw == s)
                beats.append(down
                    ? Beat(hold: 0.36, aim: .edge(x: -4 * paw, depth: 82), wrist: 0.05 * paw, bow: 0.1 * paw,
                           splay: 0.85, squash: 0.93, lift: 0, spring: press)
                    : Beat(hold: 0.36, aim: .edge(x: 0, depth: 50), wrist: -0.06 * paw, bow: 0.35 * paw,
                           splay: -0.8, squash: 1.0, lift: 0.7, spring: press))
            }
            beats.append(Beat(hold: 0.5, aim: .hidden, bow: 0.3 * paw, splay: -0.3, lift: 0.3))
            return .init(shoulder: 46 * paw, beats: beats)
        }
    }

    /// Reaches up and pulls down with its claws, one paw after the other. Your
    /// screen is a fine scratching post, and it is careful with it.
    private static func scratch(_ s: Double) -> [Performance.Part] {
        let strokes = 6
        return [-1.0, 1.0].map { paw in
            func reach(_ hold: Double) -> Beat {
                Beat(hold: hold, aim: .edge(x: 3 * paw, depth: 136), wrist: -0.04 * paw, bow: 0.15 * paw, splay: 0.9, squash: 1.04, lift: 0.8,
                     claws: 0.7, spring: Spring(response: 0.3, damping: 0.85))
            }
            // One paw is ready before the other.
            var beats = [paw == s ? reach(0.5) : Beat(hold: 0.5, aim: .edge(x: 0, depth: 52), bow: 0.25 * paw, splay: 0.2, lift: 0.4)]
            for i in 0..<strokes {
                guard i.isMultiple(of: 2) == (paw == s) else {
                    beats.append(reach(0.5))
                    continue
                }
                // Claws in first, then a long, slow pull.
                beats.append(Beat(hold: 0.12, aim: .edge(x: 3 * paw, depth: 134), bow: 0.15 * paw, splay: 0.6, squash: 0.95, claws: 1, spring: .quick))
                beats.append(Beat(hold: 0.38, aim: .edge(x: -5 * paw, depth: 58), wrist: 0.04 * paw, bow: 0.4 * paw, splay: 0.3, squash: 0.95, claws: 1,
                                  spring: Spring(response: 0.42, damping: 0.95), isScratch: true))
            }
            // There. Much better.
            beats.append(Beat(hold: 0.5, aim: .edge(x: 0, depth: 48), bow: 0.3 * paw, splay: -0.3, lift: 0.3))
            beats.append(Beat(hold: 0.5, aim: .hidden, bow: 0.3 * paw, splay: -0.3, lift: 0.3))
            return .init(shoulder: 46 * paw, beats: beats)
        }
    }

    /// In and out all over the place, for no reason. Then nothing happened.
    private static func zoomies(_ s: Double, using rng: inout some RandomNumberGenerator) -> [Performance.Part] {
        let bolt = Spring(response: 0.17, damping: 0.8)
        var parts: [Performance.Part] = [], wait = 0.0, k = s
        for _ in 0..<Int.random(in: 4...6, using: &rng) {
            let depth = Double.random(in: 90...165, using: &rng), lean = Double.random(in: 0...36, using: &rng) * k
            // It comes out somewhere else every time, so each dash is a paw of its own.
            parts.append(.init(shoulder: k * .random(in: 14...zoomiesReach, using: &rng), beats: [
                Beat(hold: wait, aim: .hidden, splay: 0.6, lift: 0.6),
                Beat(hold: 0.14, aim: .edge(x: lean, depth: depth), wrist: 0.15 * k, bow: 0.2 * k, splay: 1.2, squash: 1.08, lift: 0.6, spring: bolt),
                Beat(hold: 0.07, aim: .edge(x: lean, depth: depth - 12), wrist: -0.3 * k, bow: 0.4 * k, splay: 1.2, squash: 0.88, lift: 0.2, spring: bolt),
                Beat(hold: 0.2, aim: .hidden, splay: 0.6, squash: 1.06, lift: 0.6, spring: bolt),
            ]))
            wait += 0.36
            k = -k
        }
        parts.append(.init(beats: [
            Beat(hold: wait + 0.7, aim: .hidden),
            Beat(hold: 0.8, aim: .edge(x: 0, depth: 20), wrist: 0.08 * s, splay: -0.3, lift: 0.2, spring: .lazy),
            // Who, me?
            Beat(hold: 0.6, aim: .edge(x: 6 * s, depth: 34), wrist: -0.24 * s, bow: 0.3 * s, splay: 0.3, lift: 0.2, spring: .lazy),
            Beat(hold: 0.5, aim: .hidden, splay: -0.3, lift: 0.3, spring: .lazy),
        ]))
        return parts
    }
    /// How far aside it bolts from.
    private static let zoomiesReach = 46.0
    /// Half the room needed by paws that come out side by side.
    static let sprawl: CGFloat = 98

    /// Two paws open and close at something they can't have. Gimme.
    private static func grabby(_ s: Double) -> [Performance.Part] {
        [-1.0, 1.0].map { paw in
            func reach(_ hold: Double, _ depth: Double, isOpen: Bool) -> Beat {
                Beat(hold: hold, aim: .toward(depth: depth), wrist: (isOpen ? 0.1 : -0.08) * paw, bow: 0.25 * paw,
                     splay: isOpen ? 1.3 : -1.2, squash: isOpen ? 1.06 : 0.9, lift: isOpen ? 0.9 : 0.5, spring: .brisk)
            }
            var beats = [
                Beat(hold: paw == s ? 0.36 : 0.48, aim: .edge(x: 0, depth: 46), bow: 0.3 * paw, lift: 0.4),
                reach(0.45, 138, isOpen: true),
            ]
            for _ in 0..<4 { beats += [reach(0.22, 122, isOpen: false), reach(0.26, 146, isOpen: true)] }
            beats += [
                reach(0.4, 158, isOpen: true),
                // Fine.
                Beat(hold: 0.4, aim: .edge(x: 0, depth: 58), wrist: 0.12 * paw, bow: 0.5 * paw, splay: -0.4, lift: 0.3, spring: .lazy),
                Beat(hold: 0.5, aim: .hidden, bow: 0.4 * paw, splay: -0.3, lift: 0.3),
            ]
            return .init(shoulder: 46 * paw, beats: beats)
        }
    }

    private static func leave(_ s: Double) -> Beat {
        Beat(hold: 0.4, aim: .hidden, bow: 0.55 * s, splay: -0.35, lift: 0.4,
             spring: Spring(response: 0.42, damping: 0.94))
    }
}
