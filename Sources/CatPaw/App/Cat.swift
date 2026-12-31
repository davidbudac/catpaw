import AppKit

/// Decides when the paw comes out and what it does.
final class Cat {
    private let stage = Stage()
    private let homecoming = Homecoming()
    private var clicks: Any?
    private var idleTimer: Timer?
    private var napTimer: Timer?
    private var trapTimer: Timer?
    /// Watches the mouse, but only while the cat is lying in wait.
    private var trap: Any?
    private var lastSniff = 0.0
    private var restingUntil = Date.distantPast
    private var lastAct: Act?
    private var lastPerch: Perch?
    /// What it is about to come back out for.
    private var sequel: Act?
    private var purr = Purr()
    private let diary = Diary()
    private var lastStyle: PawStyle?
    private var lastCoat: Coat?
    private var rng = SystemRandomNumberGenerator()

    /// Quiet time after a move, so rapid clicking doesn't summon it again.
    private static let rest: TimeInterval = 1.5
    private static let napLength: TimeInterval = 60 * 60

    var isNapping: Bool { napTimer != nil }
    /// When it wakes up by itself.
    var napEnds: Date? { napTimer?.fireDate }
    var isOut: Bool { stage.isPlaying || sequel != nil }
    var onNapChange: () -> Void = {}
    /// Called when it comes out, goes back in, falls asleep or wakes up.
    var onStir: () -> Void = {}
    var onFinish: () -> Void = {}

    init() {
        stage.onLeave = { [weak self] in
            self?.restingUntil = Date(timeIntervalSinceNow: Self.rest)
            self?.scheduleIdle()
            self?.playSequel()
            self?.onStir()
        }
        stage.onHappening = { [weak self] happening in
            self?.remember(happening)
        }
        stage.onPurr = { [weak self] in self?.hum() }
        stage.onFinish = { [weak self] in
            if self?.sequel == nil { self?.onFinish() }
        }
    }

    func start() {
        diary.moveIn()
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
        scheduleTrap()
    }

    /// Performs right away, at the cursor. `nil` lets the cat choose.
    func perform(_ act: Act? = nil, at target: CGPoint? = nil) {
        guard !stage.isPlaying else { return }
        stage.target = target
        // Only a cat does as it is asked.
        let coat = act == nil ? Coat.next(for: Preferences.coat, isCalm: isCalm, using: &rng) : Preferences.coat
        if act == nil, coat == .tiger { return prowl(at: stage.cursor) }
        if coat == .tiger, let act, let perch = lair(near: stage.cursor) { return play(act, from: perch, coat: coat) }
        let cursor = stage.cursor
        guard let perch = perch(near: cursor) else { return }
        let pool = perch.reaches(cursor, scale: Preferences.size)
            ? repertoire : repertoire.filter(Move.outOfReach.contains)
        play(act ?? .reaction(after: lastAct, from: pool, isCalm: isCalm, using: &rng).at(hour: hour), from: perch)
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
            stop()
            napTimer = .scheduledTimer(withTimeInterval: Self.napLength, repeats: false) { [weak self] _ in
                self?.napTimer = nil
                self?.onNapChange()
                self?.onStir()
            }
        }
        onNapChange()
        onStir()
    }

    /// Gone at once, and not coming back for anything.
    func stop() {
        sequel = nil
        stage.clear()
        sequel = nil
    }

    // MARK: At home

    /// What it looks like today, for its portrait.
    var look: Look { Look(coat: Preferences.coat, style: Preferences.pawStyle ?? .jelly, costume: costume) }

    private var costume: Costume? {
        pretence.costume ?? (Preferences.costumes ? Costume.worn(on: Date(), movedIn: diary.movedIn) : nil)
    }

    /// Something nice happened at home. It counts, but it is no reason to come out.
    func treasure(_ happening: Happening) {
        onHappening(happening)
        if pretence.keepsDiary { diary.record(happening) }
    }

    /// Call on every frame while it is being petted.
    func hum() {
        if Preferences.purr { purr.hum() }
    }

    var isCalm: Bool { pretence.isCalm ?? NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    private var repertoire: [Move] { isCalm ? Move.calm : Move.allCases }

    private func clicked(count: Int) {
        if stage.isPlaying {
            stage.poke(at: NSEvent.mouseLocation)
        } else if count == 2, !isNapping, Date() >= restingUntil,
                  Double.random(in: 0..<1, using: &rng) < Preferences.chance {
            perform()
        }
    }

    /// Somewhere to come from for whatever is at `cursor`.
    private func perch(near cursor: CGPoint) -> Perch? {
        perch(near: cursor, displays: NSScreen.screens.map(Display.init), scale: Preferences.size)
    }

    /// Somewhere for a tiger to come from. It wouldn't fit behind the notch.
    private func lair(near cursor: CGPoint) -> Perch? {
        perch(near: cursor, displays: NSScreen.screens.map { Display(frame: $0.frame) }, scale: Preferences.size * Coat.tiger.size)
    }

    private func perch(near cursor: CGPoint, displays: [Display], scale: CGFloat) -> Perch? {
        if let edge = pretence.edge { return Perch.on(edge, near: cursor, displays: displays, scale: scale) }
        return Perch.choose(for: cursor, displays: displays, spot: Preferences.hidingSpot, scale: scale, using: &rng)
    }

    private func prowl(at cursor: CGPoint, unprompted: Bool = false) {
        guard let perch = lair(near: cursor) else { return }
        let canReach = !unprompted && perch.reaches(cursor, scale: Preferences.size * Coat.tiger.size)
        play(.prowl(canReach: canReach, using: &rng), from: perch, coat: .tiger)
    }

    private func play(_ act: Act, from perch: Perch, coat: Coat? = nil) {
        let coat = coat ?? Preferences.coat, size = Preferences.size * coat.size
        let style = Preferences.pawStyle ?? PawStyle.next(after: lastStyle, using: &rng)
        lastAct = act
        lastStyle = style
        lastCoat = coat
        lastPerch = perch
        sequel = nil
        if case .gift = act, pretence.keepsDiary { diary.offered() }
        let place = act.halfWidth.map { perch.fitting(halfWidth: $0, scale: size) } ?? (perch, size)
        let mouse = place.perch.local(stage.cursor)
        var visitor = act.visitor(from: perch.edge, in: place.perch.room(scale: place.scale),
                                  toward: CGPoint(x: mouse.x / place.scale, y: mouse.y / place.scale),
                                  temperament: Preferences.temperament, hasWhims: !isCalm, using: &rng)
        if isCalm { visitor.keepStill() }
        onPlay(act, place.perch.edge)
        stage.play(visitor, from: place.perch, look: Look(coat: coat, style: style, costume: costume), scale: place.scale)
        onStir()
    }

    private func remember(_ happening: Happening) {
        onHappening(happening)
        if pretence.keepsDiary {
            diary.record(happening)
            if happening == .gift, case let .gift(gift) = lastAct { diary.keep(gift) }
        }
        // Petting is a good moment to remember it had something for you.
        sequel = happening == .petted && diary.isGiftDue() ? .gift(diary.nextGift(using: &rng)) : .sequel(to: happening)
    }

    private var hour: Int { pretence.hour ?? Calendar.current.component(.hour, from: Date()) }

    /// Some things have consequences: the cat comes back to where it just was.
    private func playSequel() {
        guard let act = sequel, let perch = lastPerch else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            guard let self, sequel == act, !stage.isPlaying else { return }
            play(act, from: perch, coat: lastCoat)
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
        wander()
    }

    /// Comes out unprompted.
    private func wander() {
        let mouse = NSEvent.mouseLocation
        if Coat.next(for: Preferences.coat, isCalm: isCalm, using: &rng) == .tiger { return prowl(at: mouse, unprompted: true) }
        if !isCalm, diary.isGiftDue(),
           // Within sight of you, or it might go unnoticed on a wide display.
           let perch = perch(near: mouse) {
            return play(.gift(diary.nextGift(using: &rng)), from: perch)
        }
        if let theft = Act.theft(after: lastAct, of: diary.keepsakes, isCalm: isCalm, using: &rng),
           // Near you too: it is only fair that you get to stop it.
           let perch = perch(near: mouse) {
            return play(theft, from: perch)
        }
        let displays = NSScreen.screens.map(Display.init)
        guard let perch = pretence.edge != nil ? perch(near: mouse)
                : Perch.idle(near: mouse, displays: displays, spot: Preferences.hidingSpot, scale: Preferences.size, using: &rng),
              let act = Act.idle(after: lastAct, from: repertoire, isCalm: isCalm, using: &rng)
        else { return }
        play(act.at(hour: hour), from: perch)
    }

    // MARK: Lying in wait

    /// Every so often it is in the mood to grab the cursor, should that come by.
    private func scheduleTrap() {
        trapTimer?.invalidate()
        let timer = Timer(timeInterval: .random(in: 8 * 60...20 * 60), repeats: false) { [weak self] _ in self?.setTrap() }
        timer.tolerance = 30
        RunLoop.main.add(timer, forMode: .common)
        trapTimer = timer
    }

    private func setTrap() {
        guard trap == nil else { return }
        guard Preferences.snatches, Preferences.idle, !isCalm, !isNapping else { return scheduleTrap() }
        trap = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            // A few times a second is often enough.
            guard let self, event.timestamp - lastSniff > 0.1 else { return }
            lastSniff = event.timestamp
            sniff()
        }
    }

    /// Is that a cursor?
    private func sniff() {
        guard Preferences.snatches, Preferences.idle, !isCalm, !isNapping else { return springTrap() }
        let mouse = NSEvent.mouseLocation, scale = Preferences.size
        guard !stage.isPlaying, Date() >= restingUntil, NSEvent.pressedMouseButtons == 0,
              let perch = perch(near: mouse)
        else { return }
        let local = perch.local(mouse)
        guard SnatchPlayer.isTempting(CGPoint(x: local.x / scale, y: local.y / scale)) else { return }
        springTrap()
        stage.target = nil
        play(.snatch, from: perch)
    }

    private func springTrap() {
        if let trap { NSEvent.removeMonitor(trap) }
        trap = nil
        scheduleTrap()
    }

    // MARK: For the test bench

    /// What to believe instead of the clock, the calendar and System Settings.
    struct Pretence: Equatable {
        var isCalm: Bool?
        var hour: Int?
        /// `.some(nil)` is no costume, whatever the date.
        var costume: Costume??
        var edge: Edge?
        /// Off, nothing that happens is remembered.
        var keepsDiary = true
    }

    var pretence = Pretence()
    var onPlay: (Act, Edge) -> Void = { _, _ in }
    var onHappening: (Happening) -> Void = { _ in }

    /// 1 is as usual, 0 holds still.
    var speed: Double {
        get { stage.speed }
        set { stage.speed = newValue }
    }

    /// Moves on a little while it holds still.
    func nudge(_ seconds: Double) { stage.nudge(seconds) }

    /// What it would do unprompted, without the wait.
    func wanderNow() {
        stop()
        stage.target = nil
        wander()
    }

    /// Starts lying in wait now. `false` if it wouldn't, with these settings.
    func lieInWaitNow() -> Bool {
        stop()
        setTrap()
        return trap != nil
    }

    var isLyingInWait: Bool { trap != nil }

    /// No point showing off to an empty chair.
    private static var isSomeoneWatching: Bool {
        guard let anyInput = CGEventType(rawValue: ~0) else { return true }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput) < 120
    }
}
