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
    var onFinish: () -> Void = {}

    var isPlaying: Bool { show != nil }

    func play(_ performance: Performance, from perch: Perch, coat: Coat, style: PawStyle,
              temperament: Temperament, scale: CGFloat) {
        guard show == nil else { return }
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

    /// A click at a global point; the cat pulls back if it was hit.
    func poke(at point: CGPoint) {
        guard let show, show.player.isTouching(localUnits(point, in: show)) else { return }
        self.show?.player.flinch()
    }

    func clear() {
        guard show != nil else { return }
        link?.invalidate()
        link = nil
        show = nil
        window.stage.show([], scale: 1)
        window.orderOut(nil)
        onFinish()
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard var show else { return }
        let elapsed = link.timestamp - (lastFrame ?? link.timestamp)
        lastFrame = link.timestamp
        show.player.advance(elapsed, cursor: localUnits(cursor(), in: show))
        self.show = show

        guard !show.player.isFinished else { return clear() }
        window.stage.show(show.player.paws.filter { !$0.isFinished }.map { paw in
            let pose = paw.pose
            return .init(shapes: PawArtist.shapes(for: pose, shoulder: paw.shoulder, coat: show.coat, style: show.style,
                                                  transform: show.transform),
                         lift: pose.lift)
        }, scale: show.scale)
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
