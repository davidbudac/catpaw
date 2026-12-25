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
        case .bap: parts = [.init(beats: bap(side, count: .random(in: 2...4, using: &rng)))]
        case .chase: parts = [.init(beats: chase(side, using: &rng))]
        case .wave: parts = [.init(beats: wave(side, count: .random(in: 3...4, using: &rng)))]
        case .investigate: parts = [.init(beats: investigate(side))]
        case .peek: parts = [.init(beats: peek(side))]
        case .toes: parts = [.init(beats: toes(side))]
        case .stretch: parts = [.init(beats: stretch(side))]
        case .knead: parts = knead(side)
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
    private static func bap(_ s: Double, count: Int) -> [Beat] {
        var beats = [
            Beat(hold: 0.16, aim: .edge(x: 0, depth: 34), bow: 0.3 * s, lift: 0.5, spring: .brisk),
            Beat(hold: 0.40, aim: .cursor(closeness: 0.95, side: 14 * s, short: 22), wrist: 0.3 * s,
                 bow: 0.5 * s, splay: 0.6, lift: 1.2, spring: Spring(response: 0.32, damping: 0.82)),
        ]
        for tap in 0..<count {
            let k = tap.isMultiple(of: 2) ? s : -s
            beats.append(Beat(hold: 0.115, aim: .cursor(closeness: 1, side: -4 * k), wrist: -0.12 * k,
                              bow: 0.3 * s, splay: -0.1, squash: 0.84, lift: 0,
                              spring: Spring(response: 0.12, damping: 0.8)))
            beats.append(Beat(hold: 0.155, aim: .cursor(closeness: 0.97, side: -16 * k, short: 20),
                              wrist: -0.3 * k, bow: 0.5 * s, splay: 0.6, squash: 1.04, lift: 1.1,
                              spring: .quick))
        }
        beats.append(Beat(hold: 0.35, aim: .cursor(closeness: 1), bow: 0.3 * s, splay: 0.2,
                          squash: 0.93, lift: 0, spring: .quick))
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

    private static func leave(_ s: Double) -> Beat {
        Beat(hold: 0.4, aim: .hidden, bow: 0.55 * s, splay: -0.35, lift: 0.4,
             spring: Spring(response: 0.42, damping: 0.94))
    }
}
