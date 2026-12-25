import AppKit

/// Puts a performance on screen, tracking the cursor and drawing at the
/// display's own refresh rate. Costs nothing between performances.
final class Stage: NSObject {
    private struct Show {
        var player: PerformancePlayer
        var perch: Perch
        var coat: Coat
        var style: PawStyle
        var scale: CGFloat
        var transform: CGAffineTransform
    }

    private let window = StageWindow()
    private var show: Show?
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval?

    /// What the cat is after; replaceable so a move can be aimed at a fixed point.
    var cursor: () -> CGPoint = { NSEvent.mouseLocation }

    /// Called when the last paw has left, or the show was cut short.
    var onLeave: () -> Void = {}
    /// Called when nothing is left to see, prints included.
    var onFinish: () -> Void = {}

    /// Whether a paw is out. Prints left behind don't keep the next one away.
    var isPlaying: Bool { show.map { !$0.player.hasLeft } ?? false }

    override init() {
        super.init()
        // The global monitor only hears about clicks that go to other apps.
        window.stage.onClick = { [weak self] in self?.poke(at: $0) }
    }

    func play(_ performance: Performance, from perch: Perch, coat: Coat, style: PawStyle,
              temperament: Temperament, scale: CGFloat) {
        guard !isPlaying else { return }
        strike()
        let frame = perch.stageFrame(scale: scale)
        window.setFrame(frame, display: false)
        show = Show(player: PerformancePlayer(performance, temperament: temperament), perch: perch, coat: coat, style: style,
                    scale: scale, transform: perch.transform(into: frame, scale: scale))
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
        window.stage.show([], scale: 1)
        window.orderOut(nil)
        window.ignoresMouseEvents = true
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard var show else { return }
        let elapsed = link.timestamp - (lastFrame ?? link.timestamp)
        lastFrame = link.timestamp
        show.player.advance(elapsed, cursor: localUnits(cursor(), in: show))
        let isLeaving = isPlaying && show.player.hasLeft
        self.show = show
        catchClicks(in: show)
        if isLeaving { onLeave() }

        guard !show.player.isFinished else { return clear() }
        let prints = show.player.prints.map { print in
            StageView.Drawing(shapes: PawArtist.print(for: print.pose, shoulder: print.shoulder, coat: show.coat,
                                                      style: show.style, transform: show.transform),
                              lift: nil, opacity: print.opacity * PawArtist.printStrength)
        }
        window.stage.show(prints + show.player.paws.filter { !$0.isFinished }.map { paw in
            let pose = paw.pose
            return .init(shapes: PawArtist.shapes(for: pose, shoulder: paw.shoulder, coat: show.coat, style: show.style,
                                                  transform: show.transform),
                         lift: pose.lift)
        }, scale: show.scale)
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
