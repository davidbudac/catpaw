import AppKit

/// Puts a performance on screen, tracking the cursor and drawing at the
/// display's own refresh rate. Costs nothing between performances.
final class Stage: NSObject {
    private struct Show {
        var player: any Visitor
        var perch: Perch
        var look: Look
        var scale: CGFloat
        var transform: CGAffineTransform
    }

    private let window = StageWindow()
    private var show: Show?
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval?

    /// A fixed point for the cat to be after instead of the cursor.
    var target: CGPoint?
    /// What the cat is after.
    var cursor: CGPoint { target ?? NSEvent.mouseLocation }
    /// Where the cursor was last dragged to, and where that put it: it only
    /// stops at whole points. Any further and it was you.
    private var tether: (asked: CGPoint, landed: CGPoint)?

    /// How fast time passes on stage. Only the test bench changes it.
    var speed = 1.0
    /// Time still to be made up for, whatever the speed.
    private var owed = 0.0

    /// Moves on by this much, even at a standstill.
    func nudge(_ seconds: Double) {
        if show != nil { owed += seconds }
    }

    /// Called when the last paw has left, or the show was cut short.
    var onLeave: () -> Void = {}
    /// Called when something worth remembering happens.
    var onHappening: (Happening) -> Void = { _ in }
    /// Called on every frame while the cat is being petted.
    var onPurr: () -> Void = {}
    /// Called when nothing is left to see, prints included.
    var onFinish: () -> Void = {}

    /// Whether a paw is out. Prints left behind don't keep the next one away.
    var isPlaying: Bool { show.map { !$0.player.hasLeft } ?? false }

    override init() {
        super.init()
        // The global monitor only hears about clicks that go to other apps.
        window.stage.onClick = { [weak self] in self?.poke(at: $0) }
        window.stage.onRelease = { [weak self] in self?.show?.player.release() }
    }

    func play(_ player: any Visitor, from perch: Perch, look: Look, scale: CGFloat) {
        guard !isPlaying else { return }
        strike()
        let frame = perch.stageFrame(scale: scale, wholeScreen: player.needsWholeScreen)
        window.setFrame(frame, display: false)
        show = Show(player: player, perch: perch, look: look, scale: scale,
                    transform: perch.transform(into: frame, scale: scale))
        window.stage.show([], scale: scale)
        window.orderFrontRegardless()
        lastFrame = nil
        link = window.stage.displayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)    // keep moving while a menu is open
    }

    /// A click at a global point; the cat reacts if it was hit.
    func poke(at point: CGPoint) {
        guard let show else { return }
        self.show?.player.poke(at: localUnits(point, in: show))
    }

    func clear() {
        guard show != nil else { return }
        let wasPlaying = isPlaying
        strike()
        if wasPlaying { onLeave() }
        onFinish()
    }

    /// Takes everything off the screen.
    private func strike() {
        link?.invalidate()
        link = nil
        show = nil
        tether = nil
        owed = 0
        window.stage.show([], scale: 1)
        window.orderOut(nil)
        window.ignoresMouseEvents = true
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard var show else { return }
        let elapsed = (link.timestamp - (lastFrame ?? link.timestamp)) * speed + owed
        owed = 0
        lastFrame = link.timestamp
        var cursor = cursor
        if let tether { cursor = CGPoint(x: tether.asked.x + cursor.x - tether.landed.x, y: tether.asked.y + cursor.y - tether.landed.y) }
        // Whatever you are clicking or dragging is yours.
        if NSEvent.pressedMouseButtons != 0 { show.player.letGo() }
        show.player.advance(elapsed, cursor: localUnits(cursor, in: show))
        drag(in: show)
        let happenings = show.player.collectHappenings()
        let isLeaving = isPlaying && show.player.hasLeft
        self.show = show
        catchClicks(in: show)
        happenings.forEach(onHappening)
        if show.player.isPurring { onPurr() }
        if isLeaving { onLeave() }

        guard !show.player.isFinished else { return clear() }
        window.stage.show(show.player.drawings(show.look, in: show.transform), scale: show.scale)
    }

    /// Takes the cursor along while the paw has hold of it. Moving it, like
    /// watching it, needs no permission.
    private func drag(in show: Show) {
        // At a standstill it would never let go.
        guard speed > 0, let hold = show.player.hold, target == nil, NSEvent.pressedMouseButtons == 0 else { return tether = nil }
        let asked = show.perch.global(CGPoint(x: hold.x * show.scale, y: hold.y * show.scale))
        // Quartz counts down from the top of the first screen.
        guard let top = NSScreen.screens.first?.frame.maxY,
              CGWarpMouseCursorPosition(CGPoint(x: asked.x, y: top - asked.y)) == .success else { return tether = nil }
        // Or the mouse would go dead for a moment, and you couldn't pull back.
        CGAssociateMouseAndMouseCursorPosition(1)
        tether = (asked, NSEvent.mouseLocation)
    }

    /// Takes the mouse only while it is on a paw that wants the click.
    private func catchClicks(in show: Show) {
        // Leave a press or a drag that is under way with whoever has it.
        guard NSEvent.pressedMouseButtons == 0 else { return }
        let ignores = !show.player.catchesClick(at: localUnits(NSEvent.mouseLocation, in: show))
        if window.ignoresMouseEvents != ignores { window.ignoresMouseEvents = ignores }
    }

    private func localUnits(_ point: CGPoint, in show: Show) -> CGPoint {
        let local = show.perch.local(point)
        return CGPoint(x: local.x / show.scale, y: local.y / show.scale)
    }
}

extension Display {
    init(_ screen: NSScreen) {
        frame = screen.frame
        if screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            let height = screen.safeAreaInsets.top
            // Measured from widths: the areas' own origins aren't reliably global.
            notch = CGRect(x: frame.minX + left.width, y: frame.maxY - height,
                           width: frame.width - left.width - right.width, height: height)
        }
    }
}
