import Shim

/// `Cat` and `Stage` for a web page: the same decisions, about a box on the
/// page instead of a screen. Points come in with y down, as pages count.
final class WebStage {
    private struct Show {
        var player: any Visitor
        var perch: Perch
        var look: Look
        var scale: Double
        var act: Act
    }

    private var show: Show?
    private var rng: SeededGenerator
    var display = Display(frame: CGRect(x: 0, y: 0, width: 1000, height: 600), notch: nil)
    var coat = Coat.ginger
    /// `nil` is a different one every visit.
    var style: PawStyle?
    var costume: Costume?
    var size = 1.0
    var temperament = Temperament.feline
    var isCalm = false
    var spot = HidingSpot.automatic
    private var lastAct: Act?
    private var lastPerch: Perch?
    private var lastStyle: PawStyle?
    private(set) var sequel: Act?
    private(set) var hold: CGPoint?
    private(set) var happenings: [Happening] = []

    init(seed: UInt64) { rng = SeededGenerator(seed: seed) }

    var isPlaying: Bool { show.map { !$0.player.hasLeft } ?? false }
    var isShowing: Bool { show != nil }
    var isPurring: Bool { show?.player.isPurring ?? false }
    var act: Act? { show?.act }

    private var repertoire: [Move] { isCalm ? Move.calm : Move.allCases }
    private func flipped(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: display.frame.height - p.y) }

    /// `nil` lets the cat choose.
    func perform(_ act: Act?, at cursor: CGPoint, hour: Int) {
        guard !isPlaying else { return }
        let cursor = flipped(cursor)
        guard let perch = Perch.choose(for: cursor, displays: [display], spot: spot, scale: size, using: &rng) else { return }
        let pool = perch.reaches(cursor, scale: size) ? repertoire : repertoire.filter(Move.outOfReach.contains)
        play(act ?? .reaction(after: lastAct, from: pool, isCalm: isCalm, using: &rng).at(hour: hour), from: perch, cursor: cursor)
    }

    func idle(near cursor: CGPoint, hour: Int) {
        guard !isPlaying else { return }
        let cursor = flipped(cursor)
        guard let perch = Perch.idle(near: cursor, displays: [display], spot: spot, scale: size, using: &rng),
              let act = Act.idle(after: lastAct, from: repertoire, isCalm: isCalm, using: &rng) else { return }
        play(act.at(hour: hour), from: perch, cursor: cursor)
    }

    /// From one particular place.
    func perform(_ act: Act, from edge: Edge, _ origin: CGPoint, cursor: CGPoint) {
        guard !isPlaying else { return }
        play(act, from: Perch(edge: edge, origin: flipped(origin), display: display.frame), cursor: flipped(cursor), fits: false)
    }

    func playSequel(cursor: CGPoint) {
        guard !isPlaying, let act = sequel, let perch = lastPerch else { return }
        play(act, from: perch, cursor: flipped(cursor))
    }

    private func play(_ act: Act, from perch: Perch, cursor: CGPoint, fits: Bool = true) {
        let style = style ?? PawStyle.next(after: lastStyle, using: &rng), size = size * coat.size
        (lastAct, lastStyle, lastPerch, sequel) = (act, style, perch, nil)
        let place: (perch: Perch, scale: Double) = fits ? act.halfWidth.map { perch.fitting(halfWidth: $0, scale: size) } ?? (perch, size) : (perch, size)
        let mouse = place.perch.local(cursor)
        var player = act.visitor(from: perch.edge, in: place.perch.room(scale: place.scale),
                                 toward: CGPoint(x: mouse.x / place.scale, y: mouse.y / place.scale),
                                 temperament: temperament, hasWhims: !isCalm, using: &rng)
        if isCalm { player.keepStill() }
        show = Show(player: player, perch: place.perch, look: Look(coat: coat, style: style, costume: costume), scale: place.scale, act: act)
    }

    func tick(_ dt: Double, cursor: CGPoint, isPressed: Bool) {
        happenings = []
        hold = nil
        guard var show else { return }
        if isPressed { show.player.letGo() }
        show.player.advance(dt, cursor: units(cursor, in: show))
        happenings = show.player.collectHappenings()
        for happening in happenings { sequel = .sequel(to: happening) }
        if let point = show.player.hold {
            hold = flipped(show.perch.global(CGPoint(x: point.x * show.scale, y: point.y * show.scale)))
        }
        self.show = show.player.isFinished ? nil : show
    }

    func poke(at point: CGPoint) {
        guard let show else { return }
        self.show?.player.poke(at: units(point, in: show))
    }

    func release() { show?.player.release() }

    func catches(_ point: CGPoint) -> Bool {
        guard let show else { return false }
        return show.player.catchesClick(at: units(point, in: show))
    }

    func clear() { (show, sequel) = (nil, nil) }

    func repaint() {
        show?.look.coat = coat
        if let style { show?.look.style = style }
        show?.look.costume = costume
    }

    func drawings() -> [Drawing] {
        guard let show else { return [] }
        return show.player.drawings(show.look, in: show.perch.transform(into: display.frame, scale: show.scale))
    }

    var scale: Double { show?.scale ?? 1 }
    /// Where the ball of yarn is, for a hand that wants to throw it.
    var ball: CGPoint? {
        guard let show, let ball = (show.player as? YarnPlayer)?.yarn.ball else { return nil }
        return flipped(show.perch.global(CGPoint(x: ball.x * show.scale, y: ball.y * show.scale)))
    }
    var top: Double { show?.perch.notch.map(\.height) ?? 0 }

    private func units(_ point: CGPoint, in show: Show) -> CGPoint {
        let local = show.perch.local(flipped(point))
        return CGPoint(x: local.x / show.scale, y: local.y / show.scale)
    }
}
