import AppKit
import QuartzCore

/// Transparent window that floats above the menu bar and Dock. It only exists
/// on screen while a paw is out, and lets clicks through unless told otherwise.
/// A non-activating panel, so that clicking the paw leaves the app you are
/// working in at the front.
final class StageWindow: NSPanel {
    let stage = StageView()

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        hidesOnDeactivate = false    // panels do by default, and this app is never active
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 1)
        contentView = stage
        setAccessibilityElement(false)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// AppKit would otherwise nudge the window below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Hosts one group of shape layers per paw or print. Nothing is rasterised into a
/// screen-sized bitmap; Core Animation only touches the paw itself.
final class StageView: NSView {
    private var paws: [PawLayer] = []

    /// Called with the global location of clicks that land on this view instead
    /// of what is underneath.
    var onClick: (CGPoint) -> Void = { _ in }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
    }

    /// y runs down, like the artist's coordinates. AppKit flips the layer to
    /// match this, and overrides any flipping set on the layer directly.
    override var isFlipped: Bool { true }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        onClick(window.convertPoint(toScreen: event.locationInWindow))
    }

    struct Drawing {
        var shapes: [PawShape]
        /// `nil` lies flat and casts no shadow.
        var lift: CGFloat?
        var opacity: CGFloat = 1
    }

    func show(_ drawings: [Drawing], scale: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        while paws.count < drawings.count {
            let paw = PawLayer()
            layer?.addSublayer(paw.container)
            paws.append(paw)
        }
        for (i, paw) in paws.enumerated() {
            guard i < drawings.count else {
                paw.container.isHidden = true
                continue
            }
            paw.container.isHidden = false
            paw.container.frame = bounds
            paw.update(drawings[i], scale: scale, contentsScale: window?.backingScaleFactor ?? 2)
        }
        CATransaction.commit()
    }
}

private final class PawLayer {
    let container = CALayer()
    private var pool: [CAShapeLayer] = []

    init() {
        container.shadowColor = .black
    }

    /// The higher the paw, the softer and further away its shadow.
    func update(_ drawing: StageView.Drawing, scale: CGFloat, contentsScale: CGFloat) {
        container.opacity = Float(drawing.opacity)
        container.shadowOpacity = drawing.lift == nil ? 0 : 0.26
        let lift = max(drawing.lift ?? 0, 0)
        container.shadowOffset = CGSize(width: 0, height: (2 + 7 * lift) * scale)
        container.shadowRadius = (4 + 7 * lift) * scale
        while pool.count < drawing.shapes.count {
            let layer = CAShapeLayer()
            container.addSublayer(layer)
            pool.append(layer)
        }
        for (i, layer) in pool.enumerated() {
            let shape = i < drawing.shapes.count ? drawing.shapes[i] : nil
            layer.contentsScale = contentsScale
            layer.path = shape?.path
            layer.fillColor = shape?.tint.cgColor
        }
    }
}
