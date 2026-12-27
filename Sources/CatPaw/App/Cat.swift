import AppKit

/// Decides when the paw comes out and what it does.
final class Cat {
    private let stage = Stage()
    private let homecoming = Homecoming()
    private var clicks: Any?
    private var idleTimer: Timer?
    private var napTimer: Timer?
    private var restingUntil = Date.distantPast
    private var lastAct: Act?
    private var lastPerch: Perch?
    /// What it is about to come back out for.
    private var sequel: Act?
    private var purr = Purr()
    private let diary = Diary()
    private var lastStyle: PawStyle?
    private var rng = SystemRandomNumberGenerator()

    /// Quiet time after a move, so rapid clicking doesn't summon it again.
    private static let rest: TimeInterval = 1.5
    private static let napLength: TimeInterval = 60 * 60

    var isNapping: Bool { napTimer != nil }
    var onNapChange: () -> Void = {}
    var onFinish: () -> Void = {}

    init() {
        stage.onLeave = { [weak self] in
            self?.restingUntil = Date(timeIntervalSinceNow: Self.rest)
            self?.scheduleIdle()
            self?.playSequel()
        }
        stage.onHappening = { [weak self] happening in
            self?.remember(happening)
        }
        stage.onPurr = { [weak self] in
            if Preferences.purr { self?.purr.hum() }
        }
        stage.onFinish = { [weak self] in
            if self?.sequel == nil { self?.onFinish() }
        }
    }

    func start() {
        diary.moveIn()
        Preferences.design?.prepare()
        // Watching the mouse, unlike the keyboard, needs no permission.
        clicks = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            self?.clicked(count: event.clickCount)
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.stage.clear()
        }
        homecoming.onWake = { [weak self] in self?.scheduleIdle() }    // one hello is enough
        homecoming.onReturn = { [weak self] in
            guard let self, Preferences.idle, !isNapping else { return }
            perform(.move(.wave))
        }
        homecoming.watch()
        scheduleIdle()
    }

    /// Performs right away, at the cursor. `nil` lets the cat choose.
    func perform(_ act: Act? = nil, at target: CGPoint? = nil) {
        guard !stage.isPlaying else { return }
        stage.cursor = { target ?? NSEvent.mouseLocation }
        let cursor = stage.cursor()
        let displays = NSScreen.screens.map(Display.init)
        guard let perch = Perch.choose(for: cursor, displays: displays, spot: Preferences.hidingSpot,
                                       scale: Preferences.size, using: &rng) else { return }
        let pool = perch.reaches(cursor, scale: Preferences.size)
            ? repertoire : repertoire.filter(Move.outOfReach.contains)
        play(act ?? .reaction(after: lastAct, from: pool, isCalm: isCalm, using: &rng).at(hour: Self.hour), from: perch)
    }

    /// Anyone would yawn, woken up in the middle of a nap.
    func wakeUp() {
        toggleNap()
        perform(.face(.sleepy))
    }

    func toggleNap() {
        if isNapping {
            napTimer?.invalidate()
            napTimer = nil
        } else {
            sequel = nil
            stage.clear()
            sequel = nil
            napTimer = .scheduledTimer(withTimeInterval: Self.napLength, repeats: false) { [weak self] _ in
                self?.napTimer = nil
                self?.onNapChange()
            }
        }
        onNapChange()
    }

    private var isCalm: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    private var repertoire: [Move] { isCalm ? Move.calm : Move.allCases }

    private func clicked(count: Int) {
        if stage.isPlaying {
            stage.poke(at: NSEvent.mouseLocation)
        } else if count == 2, !isNapping, Date() >= restingUntil,
                  Double.random(in: 0..<1, using: &rng) < Preferences.chance {
            perform()
        }
    }

    private func play(_ act: Act, from perch: Perch) {
        let style = Preferences.pawStyle ?? PawStyle.next(after: lastStyle, using: &rng)
        lastAct = act
        lastStyle = style
        lastPerch = perch
        sequel = nil
        if case .gift = act { diary.offered() }
        let place = act.halfWidth.map { perch.fitting(halfWidth: $0, scale: Preferences.size) } ?? (perch, Preferences.size)
        let mouse = place.perch.local(stage.cursor())
        let visitor = act.visitor(from: perch.edge, in: place.perch.room(scale: place.scale),
                                  toward: CGPoint(x: mouse.x / place.scale, y: mouse.y / place.scale),
                                  temperament: Preferences.temperament, using: &rng)
        let costume = Preferences.costumes ? Costume.worn(on: Date(), movedIn: diary.movedIn) : nil
        stage.play(visitor, from: place.perch, look: Look(coat: Preferences.coat, style: style, costume: costume, design: Preferences.design), scale: place.scale)
    }

    private func remember(_ happening: Happening) {
        diary.record(happening)
        if happening == .gift, case let .gift(gift) = lastAct { diary.keep(gift) }
        // Petting is a good moment to remember it had something for you.
        sequel = happening == .petted && diary.isGiftDue() ? .gift(diary.nextGift(using: &rng)) : .sequel(to: happening)
    }

    private static var hour: Int { Calendar.current.component(.hour, from: Date()) }

    /// Some things have consequences: the cat comes back to where it just was.
    private func playSequel() {
        guard let act = sequel, let perch = lastPerch else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            guard let self, sequel == act, !stage.isPlaying else { return }
            play(act, from: perch)
        }
    }

    // MARK: Things cats do for no reason

    private func scheduleIdle() {
        idleTimer?.invalidate()
        let timer = Timer(timeInterval: .random(in: 240...540), repeats: false) { [weak self] _ in
            self?.idle()
        }
        timer.tolerance = 20
        RunLoop.main.add(timer, forMode: .common)
        idleTimer = timer
    }

    private func idle() {
        defer { scheduleIdle() }
        guard Preferences.idle, !isNapping, !stage.isPlaying, Self.isSomeoneWatching else { return }
        let mouse = NSEvent.mouseLocation, displays = NSScreen.screens.map(Display.init)
        if !isCalm, diary.isGiftDue(),
           // Within sight of you, or it might go unnoticed on a wide display.
           let perch = Perch.choose(for: mouse, displays: displays, spot: Preferences.hidingSpot, scale: Preferences.size, using: &rng) {
            return play(.gift(diary.nextGift(using: &rng)), from: perch)
        }
        guard let perch = Perch.idle(near: mouse, displays: displays, spot: Preferences.hidingSpot, scale: Preferences.size, using: &rng),
              let act = Act.idle(after: lastAct, from: repertoire, isCalm: isCalm, using: &rng)
        else { return }
        play(act.at(hour: Self.hour), from: perch)
    }

    /// No point showing off to an empty chair.
    private static var isSomeoneWatching: Bool {
        guard let anyInput = CGEventType(rawValue: ~0) else { return true }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput) < 120
    }
}
