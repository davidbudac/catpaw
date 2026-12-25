import AppKit

/// Decides when the paw comes out and what it does.
final class Cat {
    private let stage = Stage()
    private let homecoming = Homecoming()
    private var clicks: Any?
    private var idleTimer: Timer?
    private var napTimer: Timer?
    private var restingUntil = Date.distantPast
    private var lastMove: Move?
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
        }
        stage.onFinish = { [weak self] in self?.onFinish() }
    }

    func start() {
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
            perform(.wave)
        }
        homecoming.watch()
        scheduleIdle()
    }

    /// Performs right away, at the cursor. `nil` lets the cat choose.
    func perform(_ move: Move? = nil, at target: CGPoint? = nil) {
        guard !stage.isPlaying else { return }
        stage.cursor = { target ?? NSEvent.mouseLocation }
        let cursor = stage.cursor()
        let displays = NSScreen.screens.map(Display.init)
        guard let perch = Perch.choose(for: cursor, displays: displays, spot: Preferences.hidingSpot,
                                       scale: Preferences.size, using: &rng) else { return }
        let pool = perch.reaches(cursor, scale: Preferences.size)
            ? repertoire : repertoire.filter(Move.outOfReach.contains)
        play(move ?? Move.reaction(after: lastMove, from: pool, using: &rng), from: perch)
    }

    func toggleNap() {
        if isNapping {
            napTimer?.invalidate()
            napTimer = nil
        } else {
            stage.clear()
            napTimer = .scheduledTimer(withTimeInterval: Self.napLength, repeats: false) { [weak self] _ in
                self?.napTimer = nil
                self?.onNapChange()
            }
        }
        onNapChange()
    }

    private var repertoire: [Move] {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? Move.calm : Move.allCases
    }

    private func clicked(count: Int) {
        if stage.isPlaying {
            stage.poke(at: NSEvent.mouseLocation)
        } else if count == 2, !isNapping, Date() >= restingUntil,
                  Double.random(in: 0..<1, using: &rng) < Preferences.chance {
            perform()
        }
    }

    private func play(_ move: Move, from perch: Perch) {
        let style = Preferences.pawStyle ?? PawStyle.next(after: lastStyle, using: &rng)
        lastMove = move
        lastStyle = style
        stage.play(PerformancePlayer(Choreography.perform(move, using: &rng), temperament: Preferences.temperament),
                   from: perch, look: Look(coat: Preferences.coat, style: style), scale: Preferences.size)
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
        guard Preferences.idle, !isNapping, !stage.isPlaying, Self.isSomeoneWatching,
              let perch = Perch.idle(near: NSEvent.mouseLocation, displays: NSScreen.screens.map(Display.init),
                                     spot: Preferences.hidingSpot, scale: Preferences.size, using: &rng),
              let move = Move.idle.filter({ $0 != lastMove && repertoire.contains($0) }).randomElement(using: &rng)
        else { return }
        play(move, from: perch)
    }

    /// No point showing off to an empty chair.
    private static var isSomeoneWatching: Bool {
        guard let anyInput = CGEventType(rawValue: ~0) else { return true }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput) < 120
    }
}
