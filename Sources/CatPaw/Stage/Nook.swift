import AppKit

/// The corner of the screen the cat sleeps in. Unlike the `Stage`, it can be
/// occupied for hours, so it hardly draws anything while nothing happens.
final class Nook: NSObject {
    /// What it lies on, and what lies there.
    struct Bed {
        var look: Look
        var scale: CGFloat
        var corner: Corner
        var hasCushion: Bool
    }

    /// How many pictures it takes. Breathing takes a few, an ear or an eye some more, and a cat on its feet all there are.
    private enum Pace {
        case breathing, dreaming, lively

        var range: CAFrameRateRange {
            switch self {
            case .breathing: CAFrameRateRange(minimum: 8, maximum: 15, preferred: 12)
            case .dreaming: CAFrameRateRange(minimum: 20, maximum: 30, preferred: 30)
            case .lively: .default
            }
        }
    }

    private let window = StageWindow()
    private var cat: Napper?
    private var bed: Bed?
    private var screen: NSNumber?
    private var place = (frame: CGRect.zero, origin: CGPoint.zero)
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval?
    private var isStill = false, pace = Pace.lively
    /// What it got up for.
    private var errand: (() -> Void)?

    var speed = 1.0
    private var owed = 0.0

    /// Called when it lies down or has left.
    var onStir: () -> Void = {}
    var onHappening: (Happening) -> Void = { _ in }
    /// Called when it is woken with a double-click.
    var onWake: () -> Void = {}
    /// Called on every frame while it is being petted.
    var onPurr: () -> Void = {}

    var isOccupied: Bool { cat != nil }
    /// Whether it is about to be somewhere else.
    var isGettingUp: Bool { errand != nil }

    override init() {
        super.init()
        // Somebody watching a film hasn't asked for a cat.
        window.collectionBehavior.remove(.fullScreenAuxiliary)
        // On all spaces means those of full-screen apps too, unless it says not to.
        window.collectionBehavior.insert(.fullScreenNone)
        window.stage.onClick = { [weak self] in
            guard let self else { return }
            cat?.poke(at: local($0))
        }
        window.stage.onDoubleClick = { [weak self] in self?.onWake() }
    }

    /// - Parameter isCalm: it is just there, asleep, and nothing moves.
    func occupy(_ nap: Nap, isShort: Bool, isCalm: Bool, bed: Bed, seed: UInt64) {
        guard cat == nil else { return }
        var cat = Napper(nap, isShort: isShort, seed: seed)
        if isCalm { cat.keepStill() }
        self.cat = cat
        self.bed = bed
        isStill = isCalm
        let mouse = NSEvent.mouseLocation
        screen = (NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main)?.number
        window.stage.show([], scale: 1)
        settle()
        window.orderFrontRegardless()
        if !isCalm {
            lastFrame = nil
            link = window.stage.displayLink(target: self, selector: #selector(tick))
            link?.add(to: .main, forMode: .common)
        }
        onStir()
    }

    /// The same cat, with other settings.
    func change(to bed: Bed) {
        guard cat != nil else { return }
        self.bed = bed
        settle()
    }

    /// After screens came, went or moved.
    func settle() {
        guard let bed, cat != nil, let screen = NSScreen.screens.first(where: { $0.number == screen }) ?? NSScreen.main else { return }
        self.screen = screen.number
        place = bed.corner.place(on: screen.frame, besides: screen.visibleFrame, scale: bed.scale,
                                 floor: NapArtist.floor(onCushion: bed.hasCushion), onCushion: bed.hasCushion)
        window.setFrame(place.frame, display: false)
        draw()
    }

    /// Over the edge it goes. `errand` is for when it is gone, which is soon if there is one.
    func leave(for errand: (() -> Void)? = nil, isQuick: Bool = false) {
        guard cat != nil else { return errand?() ?? () }
        if let errand { self.errand = errand }
        if isStill { return vacate() }
        cat?.leave(quickly: isQuick || errand != nil)
    }

    /// It may leave, but not for that.
    func forgetErrand() { errand = nil }

    private func vacate() {
        let errand = errand
        clear()
        errand?()
        onStir()
    }

    /// Gone at once, whatever it was up to.
    func clear() {
        guard cat != nil else { return }
        link?.invalidate()
        (link, cat, bed, self.errand) = (nil, nil, nil, nil)
        owed = 0
        window.stage.show([], scale: 1)
        window.orderOut(nil)
        window.ignoresMouseEvents = true
        pace = .lively
        onStir()
    }

    /// Moves on by this much, even at a standstill.
    func nudge(_ seconds: Double) { if cat != nil { owed += seconds } }

    @objc private func tick(_ link: CADisplayLink) {
        guard cat != nil else { return }
        let elapsed = (link.timestamp - (lastFrame ?? link.timestamp)) * speed + owed
        owed = 0
        lastFrame = link.timestamp
        let mouse = local(NSEvent.mouseLocation)
        cat?.advance(elapsed, cursor: mouse)
        guard let cat, !cat.hasLeft else { return vacate() }
        self.cat?.collectHappenings().forEach(onHappening)
        if cat.isPurring { onPurr() }
        // Leave a press or a drag that is under way with whoever has it.
        if NSEvent.pressedMouseButtons == 0, window.ignoresMouseEvents == cat.catchesClick(at: mouse) { window.ignoresMouseEvents.toggle() }
        let pace = !cat.isAsleep || cat.isPurring ? Pace.lively : cat.isResting && !cat.covers(mouse) ? .breathing : .dreaming
        if pace != self.pace {
            self.pace = pace
            link.preferredFrameRateRange = pace.range
        }
        // Not for a screen that is off, or that shows something else.
        if window.occlusionState.contains(.visible) { draw() }
    }

    private func draw() {
        guard let cat, let bed else { return }
        let transform = CGAffineTransform(translationX: place.origin.x, y: place.origin.y).scaledBy(x: bed.scale, y: bed.scale)
        window.stage.show(NapArtist.drawings(of: cat, bed.look, onCushion: bed.hasCushion, in: transform), scale: bed.scale)
    }

    /// From the screen to the cat.
    private func local(_ point: CGPoint) -> CGPoint {
        guard let bed else { return .zero }
        return CGPoint(x: (point.x - place.frame.minX - place.origin.x) / bed.scale,
                       y: (place.frame.maxY - point.y - place.origin.y) / bed.scale + (bed.hasCushion ? NapArtist.cushionHeight - 4 : 0))
    }
}

private extension NSScreen {
    var number: NSNumber? { deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber }
}
