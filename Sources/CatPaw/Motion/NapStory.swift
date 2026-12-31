/// How a cat goes to bed: what it does when. Like a `Beat`, a cue only says where to go.
struct NapCue {
    enum Way {
        /// How long it takes to get there, and how much it bounces.
        case spring(Double, Double)
        /// At its own speed.
        case over(Double, Ease)

        static let lid = Way.spring(0.13, 0.95), quick = Way.spring(0.2, 0.74), brisk = Way.spring(0.32, 0.78)
        static let bouncy = Way.spring(0.42, 0.46), easy = Way.spring(0.55, 0.86), heavy = Way.spring(0.7, 0.62)
        static let lazy = Way.spring(0.95, 0.95), slow = Way.spring(1.7, 1)
    }
    enum Ease { case inOut, out, `in` }
    /// Things that take a moment by themselves.
    enum Note { case sniff, stretchPaw, stretchBoth, relax, sigh }

    var time: Double
    var pose: [Joint: Double] = [:]
    var way = Way.easy
    var note: Note?
}

struct NapStory {
    private(set) var cues: [NapCue] = []
    /// When all four feet are on the floor.
    private(set) var landing = 0.0
    /// When it is asleep, and when nothing moves any more except by itself.
    private(set) var asleep = 0.0, end = 0.0
    /// What everything is measured from.
    private var start = 0.0

    fileprivate mutating func at(_ time: Double, _ way: NapCue.Way = .easy, _ pose: [Joint: Double]...) {
        cues.append(NapCue(time: start + time, pose: pose.reduce(into: [:]) { $0.merge($1) { $1 } }, way: way))
    }
    fileprivate mutating func at(_ time: Double, note: NapCue.Note) { cues.append(NapCue(time: start + time, note: note)) }
    fileprivate mutating func blink(_ time: Double, to open: Double = 1, for shut: Double = 0.09) {
        at(time, .lid, eyes(0))
        at(time + shut, .brisk, eyes(open))
    }

    /// - Parameter isShort: it has been there before today, and knows the way.
    init(_ nap: Nap, isShort: Bool) {
        if isShort { hopIn() } else { climbIn() }
        switch (nap, isShort) {
        case (.roll, false): roll()
        case (.loaf, false): loaf()
        case (.roll, true): rollUp()
        case (.loaf, true): foldUp()
        }
        // In the order they were written, if at the same moment.
        cues = cues.enumerated().sorted { ($0.element.time, $0.offset) < ($1.element.time, $1.offset) }.map(\.element)
    }

    /// Back over the edge, the way it came. In a hurry there is no time to stretch.
    static func leave(at time: Double, turned: Double, isQuick: Bool) -> NapStory {
        var story = NapStory()
        story.start = time
        story.at(0, .brisk, eyes(isQuick ? 1 : 0.6), [.ears: 0.9, .rest: 0, .tongue: 0, .smile: 0, .puff: 0, .yawn: 0, .curl: 0, .knead: 0, .breath: 0.02, .pace: 2.1])
        let up = isQuick ? 0.1 : 0.65, leap = isQuick ? 0.42 : 2
        if !isQuick {
            story.at(0.3, .easy, [.headUp: 42, .nod: -0.2])
            story.at(0.5, .easy, [.tailTurn: -1, .tailBend: -0.6])
            story.blink(1.6)
        }
        // Unwound the short way.
        let sit = Nap.sit.filter { ![.turn, .knead, .armsUp, .armsOver].contains($0.key) }
        story.at(up, isQuick ? .spring(0.4, 0.85) : .easy, sit, eyes(isQuick ? 1 : 0.8))
        story.at(up, .over(isQuick ? 0.4 : 0.8, .inOut), [.turn: (turned / 2 / .pi).rounded() * 2 * .pi])
        story.at(leap - 0.2, .brisk, [.y: 32, .headUp: 28, .ears: 0.2])
        story.at(leap, .quick, [.isLoose: 1, .length: 76], front(24, 22, 70), hind(8, 24, 10))
        story.at(leap, .over(0.28, .out), [.y: 92])
        story.at(leap + 0.3, .over(0.42, .in), [.y: -240])
        story.at(leap + 0.3, .easy, front(20, 24, -30), hind(8, 24, -240))
        story.end = time + leap + 1
        return story
    }

    private init() {}

    // MARK: On its way in

    /// One paw feels its way over the edge, then the other; then the rest of it, and a leap.
    private mutating func climbIn() {
        at(0, .spring(0.001, 1), [.y: -235, .isLoose: 1, .armsUp: 1, .armsOver: 1, .rise: 1.4, .arch: 0.2], front(20, 58, -70), hind(10, 24, -200))
        at(0.15, .brisk, left(20, 50, 58))
        at(0.5, .quick, left(20, 58, 13))
        at(0.74, .quick, left(24, 50, 34))
        at(0.92, .quick, left(22, 60, 13))
        at(1.12, .brisk, right(20, 52, 56))
        at(1.4, .quick, right(22, 60, 13))
        // Is anyone there?
        at(1.55, .heavy, [.y: -64, .ears: 0.9])
        at(1.6, .quick, [.ears: 0.1])
        at(1.85, .easy, [.ears: 0.95])
        at(2.2, .quick, [.gazeX: -1])
        at(2.28, .easy, [.look: -0.3, .tilt: -0.05])
        blink(2.72)
        at(2.8, .quick, [.gazeX: 1])
        at(2.88, .easy, [.look: 0.32, .tilt: 0.05])
        at(3.35, .quick, [.gazeX: 0, .gazeY: -0.2])
        at(3.4, .brisk, [.look: 0, .tilt: 0])
        at(3.5, .brisk, [.y: -98, .headUp: 34, .ears: 0.3])
        leap(at: 3.78)
        // Shakes it off.
        at(4.95, .lid, [.tilt: 0.1])
        at(5.03, .lid, [.tilt: -0.1])
        at(5.11, .lid, [.tilt: 0.07])
        at(5.19, .brisk, [.tilt: 0])
        start = 5.2
    }

    private mutating func hopIn() {
        at(0, .spring(0.001, 1), [.y: -190, .isLoose: 1, .armsUp: 1, .rise: 1.4, .arch: 0.2, .ears: 0.3], front(22, 30, -120), hind(10, 24, -200))
        leap(at: 0.06)
        start = 1.0
    }

    private mutating func leap(at time: Double) {
        at(time, .over(0.33, .out), [.y: 84])
        at(time + 0.02, .brisk, [.length: 82, .headUp: 50, .ears: -0.3, .rise: 1.3], front(22, 24, 60), hind(6, 24, 8))
        at(time + 0.2, .brisk, [.armsUp: 0, .armsOver: 0])
        at(time + 0.24, .quick, front(26, 20, 44), hind(20, 38, 40))
        at(time + 0.34, .over(0.21, .in), [.y: 40])
        at(time + 0.42, .quick, Nap.sit.filter { [.rise, .arch, .length].contains($0.key) || (Joint.leftX.rawValue...Joint.hindRightUp.rawValue).contains($0.key.rawValue) })
        // The rest of it lands a moment later.
        at(time + 0.55, .quick, [.y: 34, .headUp: 26, .ears: -0.2, .isLoose: 0])
        at(time + 0.55, .lid, eyes(0.3))
        at(time + 0.68, .bouncy, [.y: 42, .headUp: 42, .ears: 0.6, .gazeY: 0], eyes(1))
        landing = start + time + 0.56
    }

    // MARK: A cinnamon roll

    private mutating func roll() {
        let bed = Nap.rolled
        // This spot?
        at(0.1, .brisk, [.gazeY: 1], eyes(0.75))
        at(0.18, .easy, [.nod: 0.9, .headUp: 30, .headAhead: 20, .ears: 0.8])
        at(0.35, note: .sniff)
        blink(0.95, to: 0.6)
        // Biscuits
        at(1.05, .easy, [.knead: 1, .headUp: 34, .headAhead: 14, .nod: 0.6, .rise: 1.02, .swish: 0.55, .ears: 0.35])
        at(1.5, .lazy, eyes(0.3))
        at(1.9, .easy, eyes(0), [.smile: 1])
        at(3.2, .easy, eyes(0.7), [.smile: 0])
        at(3.3, .brisk, [.knead: 0])
        // Up, and around, head first
        at(3.5, .easy, Nap.stand, [.gazeY: 0.6])
        at(3.6, .quick, [.gazeX: 0.9])
        at(3.7, .easy, [.look: 0.5, .nod: 0.55, .headUp: 30, .bend: 0.55])
        at(3.85, .over(3.3, .inOut), [.turn: bed[.turn]! + 2 * .pi])
        at(4, .lazy, [.tailTurn: 0.3, .tailBend: 0.9, .tailRise: 0.75])
        blink(6.4, to: 0.6)
        lieDownRound(at: 6.75)
        // A yawn: up, back, wide, and the tongue
        at(7.75, .lazy, [.headUp: 46, .nod: -0.9, .tilt: -0.1, .ears: -0.7])
        at(7.8, .easy, [.yawn: 0.35])
        at(7.95, .easy, eyes(0), [.smile: 0])
        at(8.05, .lazy, [.yawn: 1.12])
        at(8.3, .easy, [.curl: 1])
        at(8.5, .lazy, right(54, 12, 15))
        at(8.6, note: .stretchPaw)
        at(9.05, .easy, [.yawn: 0.12, .curl: 0, .headUp: 36, .nod: 0.3, .smile: 0, .ears: 0.3])
        at(9.1, note: .relax)
        // Does the mouth still fit?
        for (time, open) in [(9.35, 0.0), (9.5, 0.16), (9.62, 0), (9.74, 0.12), (9.86, 0)] { at(time, .quick, [.yawn: open]) }
        at(9.5, .easy, eyes(0.45))
        at(9.6, .easy, bed.filter { [.rightX, .rightOut, .rightUp].contains($0.key) })
        // Around the paws, and the lid on
        at(10, .easy, [.gazeX: 0.8, .gazeY: 0.9])
        at(10.05, .lazy, [.headUp: 35, .headAside: 16, .headAhead: 24, .look: 0.55, .tilt: 0.02, .nod: 0.6])
        wrapTail(at: 10.2)
        at(10.9, .slow, eyes(0), bed.filter { Self.head.contains($0.key) })
        at(11.5, .lazy, [.rest: 0.5])
        // A wiggle, until it lies right
        for (time, x, tilt) in [(12.0, 12.0, -0.37), (12.16, 4, -0.26), (12.32, 11, -0.33)] { at(time, .quick, [.x: x, .tilt: tilt]) }
        at(12.48, .easy, [.x: bed[.x]!, .tilt: bed[.tilt]!])
        dropOff(at: 12.6)
        at(13.4, .slow, [.smile: 0.12])
        (asleep, end) = (start + 12.6, start + 14.4)
    }

    /// Once around is plenty.
    private mutating func rollUp() {
        let bed = Nap.rolled
        at(0.05, .easy, Nap.stand, [.gazeY: 0.6, .gazeX: 0.9])
        at(0.12, .easy, [.look: 0.5, .nod: 0.55, .headUp: 30, .bend: 0.55])
        at(0.15, .over(1.5, .inOut), [.turn: bed[.turn]!])
        at(0.3, .lazy, [.tailTurn: 0.3, .tailBend: 0.9, .tailRise: 0.75])
        at(0.9, .lazy, eyes(0.6))
        lieDownRound(at: 1.4)
        at(2.2, .easy, [.headUp: 38, .nod: -0.45, .ears: -0.4, .yawn: 0.6], eyes(0))
        at(2.65, .easy, [.yawn: 0, .nod: 0.4, .ears: 0.3])
        wrapTail(at: 2.6)
        at(2.9, .spring(1.2, 1), bed.filter { Self.head.contains($0.key) })
        at(3.4, .lazy, [.rest: 0.5])
        dropOff(at: 4)
        at(4.6, .slow, [.smile: 0.12])
        (asleep, end) = (start + 4, start + 6)
    }

    /// Hips first, and the rest of it after.
    private mutating func lieDownRound(at time: Double) {
        let bed = Nap.rolled
        at(time, .heavy, bed.filter { [.y, .hips, .flat, .thigh, .thighApart, .thighAhead, .thighUp, .tailRoot].contains($0.key) || Self.hindFeet.contains($0.key) },
           [.isLoose: 1, .rise: 0.2, .tailTurn: -0.5, .tailBend: -1.5, .tailRise: -0.05, .tailArch: 0.5, .tail: 125])
        at(time + 0.3, .spring(0.8, 0.8), bed.filter { [.x, .z, .bend, .length, .belly, .shoulders].contains($0.key) || Self.frontFeet.contains($0.key) },
           [.rise: 0, .arch: 0, .headAhead: 24, .headUp: 38, .headAside: 4, .look: 0.3, .nod: 0.1, .gazeX: 0, .gazeY: 0])
    }

    private mutating func wrapTail(at time: Double) {
        let bed = Nap.rolled
        at(time, .spring(1.5, 0.8), [.tailOver: 1, .tailRise: -0.02, .swish: 0.05], bed.filter { [.tailTurn, .tailBend, .tailArch, .tail].contains($0.key) })
        at(time + 1, .lazy, [.tailRise: bed[.tailRise]!])
    }

    // MARK: A loaf

    private mutating func loaf() {
        let bed = Nap.loafed
        // Up, sideways, and a good stretch
        at(0.1, .quick, [.gazeX: -0.8])
        at(0.15, .easy, Nap.stand, [.nod: 0])
        at(0.3, .over(1, .inOut), [.turn: bed[.turn]!, .look: 0.8])
        at(0.9, .quick, [.gazeX: 0])
        at(1.45, .lazy, [.rise: -0.42, .y: 70, .length: 88, .headUp: 34, .headAhead: 24, .tailRise: 0.9, .tailArch: 1.3, .ears: -0.2, .isLoose: 1], front(40, 20))
        at(1.6, .easy, eyes(0), [.smile: 0.8])
        at(1.75, note: .stretchBoth)
        at(1.9, .lazy, [.nod: -0.5])
        at(2.75, note: .relax)
        // Down, a wiggle, one paw away, then the other
        settle(at: 2.8)
        for (time, x) in [(3.35, 28.0), (3.5, 16), (3.65, 27)] { at(time, .quick, [.x: x]) }
        at(3.8, .brisk, [.x: 22])
        at(3.95, .brisk, left(36, 20, 22), [.headAside: 12, .tilt: 0.05, .gazeY: 0.8, .gazeX: -0.5, .nod: 0.3])
        at(4.15, .brisk, bed.filter { Self.frontFeet.prefix(3).contains($0.key) })
        at(4.3, .spring(1.5, 0.8), bed.filter { [.tailTurn, .tailBend, .tailRise, .tailArch, .tail].contains($0.key) })
        at(4.4, .brisk, right(36, 20, 22), [.headAside: 1, .tilt: -0.05, .gazeX: 0.5])
        at(4.6, .brisk, bed.filter { Self.frontFeet.suffix(3).contains($0.key) })
        at(4.8, .easy, [.headAside: 6, .tilt: 0, .gazeX: 0, .gazeY: 0, .nod: 0])
        // Every blink is longer than the last
        blink(5.2, to: 0.8, for: 0.14)
        blink(5.9, to: 0.62, for: 0.3)
        at(6.55, .lazy, eyes(0))
        at(6.75, .slow, [.headUp: 31, .nod: 0.45, .tilt: 0.05, .ears: 0.3])
        at(7.3, .brisk, eyes(0.55), [.headUp: 38, .nod: 0.05, .tilt: 0, .ears: 0.55])
        at(7.7, .lazy, eyes(0.2))
        at(8, .easy, eyes(0))
        at(8.05, .spring(2, 1), [.headUp: 22, .headAhead: 32, .nod: 0.95, .tilt: 0.16, .ears: 0.1])
        // !
        at(8.95, .bouncy, [.headUp: 58, .headAhead: 24, .nod: -0.5, .tilt: -0.02, .ears: 1, .puff: 0.5, .pupil: 0.62, .length: 88, .rise: 0.1])
        at(8.95, .lid, eyes(1.28))
        at(9.4, .lid, [.gazeX: -1])
        at(9.5, .brisk, [.look: 0.5])
        at(9.95, .lid, [.gazeX: 1])
        at(10.05, .brisk, [.look: 1.08])
        blink(10.5)
        // Nothing happened.
        at(10.6, .easy, [.gazeX: 0, .look: bed[.look]!, .pupil: 1, .puff: 0, .headUp: 42, .nod: 0, .ears: 0.6, .length: bed[.length]!, .rise: bed[.rise]!])
        at(10.8, .lid, [.tongue: 1.2])
        at(10.9, .easy, eyes(0.7))
        at(10.98, .quick, [.tongue: 0])
        at(11.3, .lazy, eyes(0.3))
        at(11.5, .slow, [.headAside: -4, .tilt: -0.09, .nod: 0.3, .headUp: 34])
        at(12, .lazy, eyes(0))
        at(12.1, .slow, bed.filter { [.headAside, .nod, .headUp, .headAhead].contains($0.key) }, [.tilt: 0.03, .ears: 0.35])
        at(12.85, .easy, [.rest: 1])
        dropOff(at: 13.1)
        at(13.6, .slow, [.tongue: 0.95])
        (asleep, end) = (start + 13, start + 14.8)
    }

    private mutating func foldUp() {
        let bed = Nap.loafed
        at(0.05, .easy, Nap.stand, [.nod: 0])
        at(0.1, .over(0.8, .inOut), [.turn: bed[.turn]!, .look: 0.8])
        settle(at: 0.95)
        for (time, x) in [(1.4, 28.0), (1.55, 17)] { at(time, .quick, [.x: x]) }
        at(1.7, .brisk, [.x: bed[.x]!])
        at(1.8, .brisk, bed.filter { Self.frontFeet.prefix(3).contains($0.key) })
        at(1.95, .spring(1.3, 0.8), bed.filter { [.tailTurn, .tailBend, .tailRise, .tailArch, .tail].contains($0.key) })
        at(2.1, .brisk, bed.filter { Self.frontFeet.suffix(3).contains($0.key) })
        blink(1.9, to: 0.6, for: 0.2)
        at(2.6, .lazy, eyes(0))
        at(2.7, .spring(1.4, 1), bed.filter { Self.head.contains($0.key) })
        at(3.4, .easy, [.rest: 1])
        dropOff(at: 3.8)
        at(4.4, .slow, [.tongue: 0.95])
        (asleep, end) = (start + 3.8, start + 5.8)
    }

    private mutating func settle(at time: Double) {
        at(time, .heavy, Nap.loafed, [.headUp: 40, .headAhead: 28, .nod: 0, .tailTurn: -0.6, .tailBend: -1.5, .tailRise: 0, .tailArch: 0.6, .tail: 145, .smile: 0], front(38, 22))
        at(time + 0.1, .brisk, eyes(0.9))
    }

    // MARK: Asleep

    private mutating func dropOff(at time: Double) {
        at(time, note: .sigh)
        at(time + 0.1, .slow, [.breath: 0.055, .pace: 1.35, .ears: 0.2])
    }

    private static let head: [Joint] = [.headAhead, .headUp, .headAside, .look, .nod, .tilt, .ears]
    private static let frontFeet: [Joint] = [.leftX, .leftOut, .leftUp, .rightX, .rightOut, .rightUp]
    private static let hindFeet: [Joint] = [.hindLeftX, .hindLeftOut, .hindLeftUp, .hindRightX, .hindRightOut, .hindRightUp]
}

private func eyes(_ open: Double) -> [Joint: Double] { [.leftEye: open, .rightEye: open] }
private func left(_ x: Double, _ out: Double, _ up: Double = Nap.pawHeight) -> [Joint: Double] { [.leftX: x, .leftOut: out, .leftUp: up] }
private func right(_ x: Double, _ out: Double, _ up: Double = Nap.pawHeight) -> [Joint: Double] { [.rightX: x, .rightOut: out, .rightUp: up] }
private func front(_ x: Double, _ out: Double, _ up: Double = Nap.pawHeight) -> [Joint: Double] { left(x, out, up).merging(right(x, out, up)) { $1 } }
private func hind(_ x: Double, _ out: Double, _ up: Double = Nap.pawHeight) -> [Joint: Double] {
    [.hindLeftX: x, .hindLeftOut: out, .hindLeftUp: up, .hindRightX: x, .hindRightOut: out, .hindRightUp: up]
}

/// Two ways to sleep.
enum Nap: CaseIterable {
    /// Nose under its tail.
    case roll
    /// Paws tucked in, chin on the floor.
    case loaf

    var title: String { self == .roll ? "Cinnamon Roll" : "Loaf" }

    /// How high the middle of a paw is when it stands on the floor.
    static let pawHeight = 11.0

    /// What it looks like in the end.
    var pose: [Joint: Double] { self == .roll ? Self.rolled : Self.loafed }

    /// The roll is a favourite, but never three times in a row.
    static func next(after last: [Nap], using rng: inout some RandomNumberGenerator) -> Nap {
        if last.count > 1, last.suffix(2).allSatisfy({ $0 == last.last }) { return last.last == .roll ? .loaf : .roll }
        return Double.random(in: 0..<1, using: &rng) < 0.65 ? .roll : .loaf
    }

    static let sit: [Joint: Double] = [
        .x: 0, .y: 42, .z: -4, .turn: 0, .rise: 1.12, .arch: 0.4, .bend: 0, .length: 62, .hips: 54, .belly: 47, .shoulders: 34, .flat: 0.97,
        .thigh: 28, .thighApart: 40, .thighAhead: 14, .thighUp: -14,
        .headAhead: 10, .headUp: 42, .headAside: 0, .look: 0, .nod: 0, .tilt: 0, .rest: 0, .gazeX: 0, .gazeY: 0, .pupil: 1, .leftEye: 1, .rightEye: 1,
        .ears: 0.6, .smile: 0, .yawn: 0, .curl: 0, .tongue: 0,
        .tailTurn: -1.15, .tailBend: -1.5, .tailRise: 0.02, .tailArch: 0.9, .tail: 150, .tailRoot: -28, .swish: 0.25, .puff: 0,
        .leftX: 16, .leftOut: 17, .leftUp: pawHeight, .rightX: 16, .rightOut: 17, .rightUp: pawHeight,
        .hindLeftX: 42, .hindLeftOut: 46, .hindLeftUp: pawHeight, .hindRightX: 42, .hindRightOut: 46, .hindRightUp: pawHeight,
        .leftShoulder: 0, .rightShoulder: 0, .knead: 0, .breath: 0.02, .pace: 2.1, .armsUp: 0, .armsOver: 0, .tailOver: 0, .isLoose: 0,
    ]

    static let stand: [Joint: Double] = [
        .y: 66, .rise: -0.04, .arch: 0.1, .bend: 0, .length: 76, .hips: 41, .belly: 41, .shoulders: 37, .flat: 1,
        .thigh: 25, .thighApart: 24, .thighAhead: 4, .thighUp: -12, .headAhead: 30, .headUp: 40, .headAside: 0, .nod: 0.1,
        .tailTurn: 0, .tailBend: 0.7, .tailRise: 0.55, .tailArch: 1.5, .tail: 122, .tailRoot: 12, .swish: 0.6,
        .leftX: 6, .leftOut: 19, .leftUp: pawHeight, .rightX: 6, .rightOut: 19, .rightUp: pawHeight,
        .hindLeftX: -2, .hindLeftOut: 22, .hindLeftUp: pawHeight, .hindRightX: -2, .hindRightOut: 22, .hindRightUp: pawHeight, .isLoose: 0,
    ]

    static let loafed: [Joint: Double] = [
        .x: 26, .y: 41, .z: -24, .turn: -1.3, .rise: -0.02, .arch: 0.12, .bend: 0.4, .length: 104, .hips: 47, .belly: 48, .shoulders: 41, .flat: 0.93,
        .thigh: 35, .thighApart: 22, .thighAhead: 10, .thighUp: -4, .headAhead: 27, .headUp: 23, .headAside: 6, .look: 0.74, .nod: 0.4, .tilt: 0, .ears: 0.45,
        .tailTurn: -0.75, .tailBend: -2.75, .tailRise: -0.1, .tailArch: 0.1, .tail: 176, .tailRoot: -26, .swish: 0.1,
        .leftX: 33, .leftOut: 25, .leftUp: pawHeight, .rightX: 33, .rightOut: 23, .rightUp: pawHeight,
        .hindLeftX: 8, .hindLeftOut: 32, .hindLeftUp: pawHeight, .hindRightX: 16, .hindRightOut: 34, .hindRightUp: pawHeight, .isLoose: 1,
    ]

    static let rolled: [Joint: Double] = [
        .x: 8, .y: 40, .z: -34, .turn: 1.25 * .pi, .rise: 0, .arch: 0, .bend: 2.05, .length: 150, .hips: 46, .belly: 48, .shoulders: 42, .flat: 0.94,
        .thigh: 38, .thighApart: 20, .thighAhead: 14, .thighUp: -2, .headAhead: 22, .headUp: 24, .headAside: 6, .look: 0.36, .nod: 0.7, .tilt: -0.3, .ears: 0.3,
        .tailTurn: -0.8, .tailBend: -1.95, .tailRise: -0.04, .tailArch: 0.12, .tail: 180, .tailRoot: -24, .swish: 0.05,
        .leftX: 22, .leftOut: 20, .leftUp: pawHeight, .rightX: 30, .rightOut: 6, .rightUp: pawHeight,
        .hindLeftX: 40, .hindLeftOut: 24, .hindLeftUp: pawHeight, .hindRightX: 44, .hindRightOut: 30, .hindRightUp: pawHeight, .isLoose: 1,
    ]
}
