import SwiftUI

/// The cat at home, looking over the bottom edge of a picture. It watches the
/// cursor and can be petted and booped, the same as when it comes out.
struct Portrait: NSViewRepresentable {
    var look: Look
    /// How large it is for every point of height.
    var size: CGFloat = 0.0072
    /// How far it keeps below the edge, in points.
    var sink: CGFloat = 0
    var isHome = true
    var isAsleep = false
    var isCalm = false
    var onHappening: (Happening) -> Void = { _ in }
    var onPurr: () -> Void = {}

    func makeNSView(context: Context) -> PortraitView { PortraitView(self) }
    func updateNSView(_ view: PortraitView, context: Context) { view.portrait = self }
}

final class PortraitView: NSView {
    var portrait: Portrait {
        didSet {
            if portrait.isHome != oldValue.isHome || portrait.isAsleep != oldValue.isAsleep { settle() }
            if portrait.isCalm { draw() }
        }
    }
    private let stage = StageView()
    private var player: FacePlayer
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval?

    init(_ portrait: Portrait) {
        self.portrait = portrait
        var rng = SystemRandomNumberGenerator()
        player = FacePlayer(.curious, edge: .bottom, temperament: Preferences.temperament, using: &rng)
        super.init(frame: .zero)
        addSubview(stage)
        settle()
        setAccessibilityElement(false)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func mouseDown(with event: NSEvent) { player.poke(at: local(event.locationInWindow)) }

    override func layout() {
        super.layout()
        stage.frame = bounds
        draw()
    }

    /// Nothing moves while nobody can see it.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        link?.invalidate()
        link = nil
        lastFrame = nil
        guard window != nil, !portrait.isCalm else { return }
        link = displayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }

    private func settle() {
        if portrait.isHome { player.stay(asleep: portrait.isAsleep) } else { player.leave() }
        guard portrait.isCalm else { return }
        // For those who would rather nothing moved: straight to how it ends up, but not in the middle of a blink.
        let end = player.time + 2
        while player.time < end || (portrait.isHome && !portrait.isAsleep && player.pose.open < 0.95) {
            player.advance(1.0 / 60, cursor: CGPoint(x: 0, y: -200))
        }
    }

    private var scale: CGFloat { portrait.size * bounds.height }
    private var perch: CGAffineTransform {
        CGAffineTransform(translationX: bounds.midX, y: bounds.maxY - 2 + portrait.sink).rotated(by: Edge.bottom.angle).scaledBy(x: scale, y: scale)
    }

    private func local(_ point: CGPoint) -> CGPoint { bounds.isEmpty ? .zero : convert(point, from: nil).applying(perch.inverted()) }

    @objc private func tick(_ link: CADisplayLink) {
        guard let window, !bounds.isEmpty else { return }
        player.advance(link.timestamp - (lastFrame ?? link.timestamp), cursor: local(window.mouseLocationOutsideOfEventStream))
        lastFrame = link.timestamp
        player.collectHappenings().forEach(portrait.onHappening)
        if player.isPurring { portrait.onPurr() }
        draw()
    }

    private func draw() {
        guard !bounds.isEmpty else { return }
        stage.show(player.isFinished ? [] : player.drawings(portrait.look, in: perch), scale: scale)
    }
}
