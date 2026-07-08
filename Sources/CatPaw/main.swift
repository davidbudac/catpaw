import AppKit

// ---------------------------------------------------------------------------
// CatPaw — a tiny proof-of-concept.
//
// A background agent (menu-bar only, no Dock icon) floats a transparent,
// click-through window over the notch. When you double-click ANYWHERE, there's
// a ~20% chance a cat paw lunges out from behind the notch and snatches at your
// cursor, then retreats. The illusion works because the notch is an opaque
// hardware cutout: the paw's shoulder is hidden inside it.
//
// Quit / test via the 🐾 menu-bar icon.
// ---------------------------------------------------------------------------

// MARK: - Palette (soft, cute)

enum Palette {
    static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    static func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a)
    }
    static let furTop = c(0.36, 0.36, 0.41)
    static let furBot = c(0.20, 0.20, 0.24)
    static let bean   = c(0.97, 0.68, 0.74)
    static let beanHi = c(1.00, 0.80, 0.85)
    static let claw   = c(0.98, 0.95, 0.91)
    static let shine  = c(1, 1, 1, 0.12)
}

// MARK: - Notch geometry

struct NotchInfo {
    let screen: NSScreen
    let centerX: CGFloat
    let topY: CGFloat
    let width: CGFloat
    let height: CGFloat

    static func detect() -> NotchInfo {
        let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 })
            ?? NSScreen.main ?? NSScreen.screens[0]
        let frame = screen.frame
        let inset = screen.safeAreaInsets.top
        if inset > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let w = frame.width - left.width - right.width
            return NotchInfo(screen: screen, centerX: frame.minX + left.width + w / 2,
                             topY: frame.maxY, width: w, height: inset)
        }
        return NotchInfo(screen: screen, centerX: frame.midX, topY: frame.maxY,
                         width: 200, height: 32)
    }
}

// MARK: - Easing

enum Ease {
    static func outCubic(_ t: Double) -> Double { 1 - pow(1 - t, 3) }
    static func inOutCubic(_ t: Double) -> Double {
        t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }
    static func outBack(_ t: Double, _ s: Double = 1.9) -> Double {
        let c3 = s + 1
        return 1 + c3 * pow(t - 1, 3) + s * pow(t - 1, 2)
    }
    static func lerp(_ a: CGFloat, _ b: CGFloat, _ t: Double) -> CGFloat {
        a + (b - a) * CGFloat(t)
    }
}

// MARK: - The paw view (pure vector, no assets)

final class PawView: NSView {
    var armLength: CGFloat = -80   // shoulder→palm distance; deeply negative = hidden behind notch
    var aim: CGFloat = 0           // swing around the shoulder (radians)
    var squash: CGFloat = 1        // >1 stretch along the arm, <1 squash (area-preserving)
    var claw: CGFloat = 0          // 0 retracted … 1 fully out

    override var isFlipped: Bool { true }  // y grows downward — natural for reaching down

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(dirtyRect)
        guard armLength > -30 else { return }  // fully tucked away

        ctx.saveGState()
        ctx.translateBy(x: bounds.width / 2, y: -6)   // shoulder, hidden in the notch
        ctx.rotate(by: aim)

        drawArm(ctx, length: armLength)

        ctx.saveGState()
        ctx.translateBy(x: 0, y: armLength)
        let sy = squash, sx = 1 / sqrt(squash)          // squash & stretch, area-preserving
        ctx.scaleBy(x: sx, y: sy)
        drawPaw(ctx)
        ctx.restoreGState()

        ctx.restoreGState()
    }

    private func fill(_ ctx: CGContext, _ path: CGPath, from p0: CGPoint, to p1: CGPoint,
                      _ a: NSColor, _ b: NSColor) {
        ctx.saveGState(); ctx.addPath(path); ctx.clip()
        let g = CGGradient(colorsSpace: Palette.space,
                           colors: [a.cgColor, b.cgColor] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(g, start: p0, end: p1,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    private func drawArm(_ ctx: CGContext, length: CGFloat) {
        let w: CGFloat = 30
        let rect = CGRect(x: -w/2, y: -16, width: w, height: length + 16)
        let path = CGPath(roundedRect: rect, cornerWidth: w/2, cornerHeight: w/2, transform: nil)
        fill(ctx, path, from: CGPoint(x: 0, y: -16), to: CGPoint(x: 0, y: length),
             Palette.furTop, Palette.furBot)
    }

    private func drawPaw(_ ctx: CGContext) {
        // ---- Silhouette (palm + 4 toes), filled with one vertical gradient so overlaps are seamless.
        let toeXs: [CGFloat] = [-19, -6.4, 6.4, 19]
        let toeY: CGFloat = 21
        let sil = CGMutablePath()
        sil.addEllipse(in: CGRect(x: -31, y: -30, width: 62, height: 58))            // palm
        for x in toeXs { sil.addEllipse(in: CGRect(x: x - 8, y: toeY - 10, width: 16, height: 24)) }
        fill(ctx, sil, from: CGPoint(x: 0, y: -30), to: CGPoint(x: 0, y: toeY + 14),
             Palette.furTop, Palette.furBot)

        // ---- Claws (extend on the grab)
        if claw > 0.02 {
            let len = 9 * claw
            for x in toeXs {
                let cl = CGMutablePath()
                cl.move(to: CGPoint(x: x - 3, y: toeY + 10))
                cl.addLine(to: CGPoint(x: x, y: toeY + 10 + len))
                cl.addLine(to: CGPoint(x: x + 3, y: toeY + 10))
                cl.closeSubpath()
                ctx.addPath(cl); Palette.claw.setFill(); ctx.fillPath()
            }
        }

        // ---- Beans (soft pink, with a lighter core)
        beanEllipse(ctx, CGRect(x: -12, y: -2, width: 24, height: 22))     // central pad
        for x in [-13.5, -4.5, 4.5, 13.5] as [CGFloat] {
            beanEllipse(ctx, CGRect(x: x - 4.5, y: 11, width: 9, height: 10))
        }

        // ---- Top shine
        ctx.addPath(CGPath(ellipseIn: CGRect(x: -18, y: -22, width: 36, height: 18), transform: nil))
        Palette.shine.setFill(); ctx.fillPath()
    }

    private func beanEllipse(_ ctx: CGContext, _ r: CGRect) {
        let p = CGPath(ellipseIn: r, transform: nil)
        fill(ctx, p, from: CGPoint(x: 0, y: r.minY), to: CGPoint(x: 0, y: r.maxY),
             Palette.beanHi, Palette.bean)
    }
}

// MARK: - Snatch animation (keyframed for crispness)

final class PawController {
    let view: PawView
    private var animating = false
    private var t: TimeInterval = 0
    private var targetDist: CGFloat = 200
    private var targetAim: CGFloat = 0

    // Short rest after a snatch so rapid double-clicks can't retrigger it.
    private let cooldownDuration: TimeInterval = 1.2
    private var cooldown: TimeInterval = 0

    init(view: PawView) { self.view = view }

    var canSnatch: Bool { !animating && cooldown <= 0 }

    /// Begin a snatch aimed at a point given in the view's coordinate space.
    func snatch(toViewPoint p: CGPoint) {
        guard canSnatch else { return }
        let dx = p.x - view.bounds.width / 2
        let dy = max(20, p.y + 6)                        // stay in the downward hemisphere
        targetDist = min(max(hypot(dx, dy), 90), view.bounds.height - 40)
        targetAim = max(-1.15, min(1.15, atan2(-dx, dy)))
        t = 0
        animating = true
    }

    func tick(_ dt: TimeInterval) {
        guard animating else {
            if cooldown > 0 { cooldown = max(0, cooldown - dt) }
            return
        }
        t += dt

        // Timeline (seconds): peek → lunge → grab → retreat
        let peek = 0.09, lunge = 0.20, grab = 0.15, retreat = 0.52
        let end = peek + lunge + grab + retreat

        if t < peek {                                    // quick little emerge
            let u = Ease.outCubic(t / peek)
            view.armLength = Ease.lerp(-80, 34, u)
            view.aim = Ease.lerp(0, targetAim * 0.35, u)
            view.squash = Ease.lerp(1, 1.06, u)
            view.claw = 0
        } else if t < peek + lunge {                     // lunge out with a pop
            let u = (t - peek) / lunge
            let ub = Ease.outBack(u)
            view.armLength = Ease.lerp(34, targetDist, ub)
            view.aim = Ease.lerp(targetAim * 0.35, targetAim, Ease.outCubic(u))
            view.squash = Ease.lerp(1.06, 1.26, Ease.outCubic(u))
            view.claw = CGFloat(Ease.outCubic(u))
        } else if t < peek + lunge + grab {              // clench / squash
            let u = (t - peek - lunge) / grab
            view.armLength = Ease.lerp(targetDist, targetDist - 16, Ease.inOutCubic(u))
            view.aim = targetAim + CGFloat(sin(u * .pi * 2) * 0.05)   // tiny wiggle
            view.squash = Ease.lerp(1.26, 0.82, Ease.inOutCubic(u))
            view.claw = 1
        } else if t < end {                              // smooth retreat
            let u = (t - peek - lunge - grab) / retreat
            let e = Ease.inOutCubic(u)
            view.armLength = Ease.lerp(targetDist - 16, -80, e)
            view.aim = Ease.lerp(targetAim, 0, e)
            view.squash = Ease.lerp(0.82, 1, e)
            view.claw = CGFloat(1 - Ease.outCubic(u))
        } else {
            view.armLength = -80; view.aim = 0; view.squash = 1; view.claw = 0
            animating = false
            cooldown = cooldownDuration
        }
        view.needsDisplay = true
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var controller: PawController!
    var statusItem: NSStatusItem!
    var notch: NotchInfo!
    var monitor: Any?
    private var lastTick = Date()

    private var chance: Double = {
        if let s = ProcessInfo.processInfo.environment["CATPAW_CHANCE"], let v = Double(s) { return v }
        return 0.4
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        notch = NotchInfo.detect()

        let winW = min(notch.screen.frame.width - 40, 760)
        let winH: CGFloat = 520
        let frame = NSRect(x: notch.centerX - winW / 2, y: notch.topY - winH, width: winW, height: winH)

        window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 1)

        let paw = PawView(frame: NSRect(origin: .zero, size: frame.size))
        window.contentView = paw
        window.orderFrontRegardless()
        controller = PawController(view: paw)

        // Menu-bar control.
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🐾"
        let menu = NSMenu()
        menu.addItem(withTitle: "CatPaw — \(Int(chance * 100))% snatch on double-click",
                     action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        let test = NSMenuItem(title: "Test snatch now", action: #selector(testSnatch), keyEquivalent: "t")
        test.target = self
        menu.addItem(test)
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu

        // Global double-click watcher (mouse monitoring needs NO accessibility permission).
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            guard let self, event.clickCount == 2, self.controller.canSnatch else { return }
            if Double.random(in: 0..<1) < self.chance {
                self.startSnatchAtCursor()
            }
        }

        // ~60 fps driver, fires during menu tracking too.
        let timer = Timer(timeInterval: 1.0/60.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let now = Date()
            let dt = now.timeIntervalSince(self.lastTick)
            self.lastTick = now
            self.controller.tick(min(dt, 0.05))
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    @objc private func testSnatch() { startSnatchAtCursor() }

    private func startSnatchAtCursor() {
        guard controller.canSnatch else { return }
        let m = NSEvent.mouseLocation                                  // global, bottom-left origin
        let viewPoint = CGPoint(x: m.x - window.frame.minX,
                                y: window.frame.maxY - m.y)            // → flipped view space
        controller.snatch(toViewPoint: viewPoint)
    }
}

// MARK: - Snapshot mode (offline art check: CATPAW_SNAPSHOT=1 swift run)

func renderSnapshotStrip() {
    let poses: [(String, CGFloat, CGFloat, CGFloat, CGFloat)] = [
        ("peek",  40, 0.18, 1.05, 0.2),
        ("lunge", 300, -0.5, 1.26, 1.0),
        ("grab",  286, -0.5, 0.82, 1.0),
        ("reach", 250, 0.0, 1.0, 0.7),
    ]
    let cellW: CGFloat = 300, cellH: CGFloat = 380
    let img = NSImage(size: NSSize(width: cellW * CGFloat(poses.count), height: cellH))
    img.lockFocus()
    Palette.c(0.55, 0.57, 0.62).setFill()
    NSRect(x: 0, y: 0, width: cellW * CGFloat(poses.count), height: cellH).fill()
    for (i, p) in poses.enumerated() {
        let v = PawView(frame: NSRect(x: 0, y: 0, width: cellW, height: cellH))
        v.armLength = p.1; v.aim = p.2; v.squash = p.3; v.claw = p.4
        let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
        v.cacheDisplay(in: v.bounds, to: rep)
        rep.draw(in: NSRect(x: CGFloat(i) * cellW, y: 0, width: cellW, height: cellH))
    }
    img.unlockFocus()
    let tiff = img.tiffRepresentation!
    let png = NSBitmapImageRep(data: tiff)!.representation(using: .png, properties: [:])!
    let out = "/private/tmp/claude-501/-Users-davidbudac-catpaw-maocos/68fa9e93-f1aa-408c-b232-2be1d03aab3a/scratchpad/paw_poses.png"
    try? png.write(to: URL(fileURLWithPath: out))
    print("wrote \(out)")
}

// MARK: - Entry

if ProcessInfo.processInfo.environment["CATPAW_SNAPSHOT"] != nil {
    renderSnapshotStrip()
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)   // background agent: no Dock icon
let delegate = AppDelegate()
app.delegate = delegate
app.run()
