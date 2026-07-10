import AppKit

// ---------------------------------------------------------------------------
// CatPaw — a tiny proof-of-concept.
//
// A background agent (menu-bar only, no Dock icon) floats a transparent,
// click-through window over the notch. When you double-click ANYWHERE, there's
// a ~40% chance a cat paw lunges out from behind the notch and snatches at your
// cursor, then retreats. The illusion works because the notch is an opaque
// hardware cutout: the paw's shoulder is hidden inside it.
//
// The arm is a curved, tapered limb (bezier spine) with a wrist joint, so it
// coils, bows and flicks instead of moving like a stick. The paw has moods:
// snatch, blitz, sneak-then-pounce, soft baps, shy peeks, barely-there hints.
//
// Styles:  CATPAW_STYLE  = lilac | socks | ginger   (fur & bean colors)
// Flavors: CATPAW_FLAVOR = feline | arcade | toon   (motion personality)
//
// Quit / test via the 🐾 menu-bar icon.
// ---------------------------------------------------------------------------

// MARK: - Themes (fur & bean colors)

struct Theme {
    let armTop, armBot, pawTop, pawBot: NSColor
    let line, stripe, bean, beanHi, claw: NSColor
    let stripes: Bool

    static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    static func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a)
    }
    static let shine   = c(1, 1, 1, 0.10)
    static let sparkle = c(1, 1, 1, 0.55)

    /// Warm lilac-gray tabby.
    static let lilac = Theme(
        armTop: c(0.52, 0.49, 0.58), armBot: c(0.33, 0.30, 0.40),
        pawTop: c(0.52, 0.49, 0.58), pawBot: c(0.33, 0.30, 0.40),
        line: c(0.17, 0.15, 0.22), stripe: c(0.20, 0.18, 0.26, 0.45),
        bean: c(0.99, 0.60, 0.70), beanHi: c(1.00, 0.80, 0.86),
        claw: c(1.00, 0.97, 0.90), stripes: true)

    /// Charcoal cat wearing a white sock — tuxedo vibes.
    static let socks = Theme(
        armTop: c(0.33, 0.31, 0.37), armBot: c(0.20, 0.19, 0.24),
        pawTop: c(0.99, 0.98, 0.97), pawBot: c(0.87, 0.85, 0.89),
        line: c(0.15, 0.14, 0.19), stripe: c(0.12, 0.11, 0.16, 0.4),
        bean: c(0.99, 0.58, 0.68), beanHi: c(1.00, 0.78, 0.84),
        claw: c(0.80, 0.74, 0.80), stripes: false)

    /// Creamsicle ginger tabby.
    static let ginger = Theme(
        armTop: c(0.96, 0.73, 0.46), armBot: c(0.86, 0.55, 0.30),
        pawTop: c(0.98, 0.80, 0.55), pawBot: c(0.88, 0.60, 0.35),
        line: c(0.44, 0.23, 0.12), stripe: c(0.72, 0.40, 0.18, 0.5),
        bean: c(1.00, 0.62, 0.62), beanHi: c(1.00, 0.80, 0.78),
        claw: c(1.00, 0.97, 0.88), stripes: true)

    static func named(_ s: String?) -> Theme {
        switch s {
        case "lilac":  return .lilac
        case "ginger": return .ginger
        default:       return .socks
        }
    }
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
    static func inCubic(_ t: Double) -> Double { t * t * t }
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

// MARK: - The arm's spine (a cubic bezier, so the limb can bow)

private struct Spine {
    let p0, c1, c2, p3: CGPoint

    func point(_ t: CGFloat) -> CGPoint {
        let u = 1 - t
        let x = u*u*u*p0.x + 3*u*u*t*c1.x + 3*u*t*t*c2.x + t*t*t*p3.x
        let y = u*u*u*p0.y + 3*u*u*t*c1.y + 3*u*t*t*c2.y + t*t*t*p3.y
        return CGPoint(x: x, y: y)
    }
    func tangent(_ t: CGFloat) -> CGPoint {
        let u = 1 - t
        let x = 3*u*u*(c1.x-p0.x) + 6*u*t*(c2.x-c1.x) + 3*t*t*(p3.x-c2.x)
        let y = 3*u*u*(c1.y-p0.y) + 6*u*t*(c2.y-c1.y) + 3*t*t*(p3.y-c2.y)
        return CGPoint(x: x, y: y)
    }
    /// Rotation that aligns local +y (down the arm) with the spine direction at t.
    func angle(_ t: CGFloat) -> CGFloat {
        let d = tangent(t)
        return atan2(-d.x, d.y)
    }
}

// MARK: - The paw view (pure vector, no assets)

final class PawView: NSView {
    var theme: Theme = .lilac
    var armLength: CGFloat = -80   // shoulder→palm distance; deeply negative = hidden behind notch
    var aim: CGFloat = 0           // swing around the shoulder (radians)
    var squash: CGFloat = 1        // >1 stretch along the arm, <1 squash (area-preserving)
    var claw: CGFloat = 0          // 0 retracted … 1 fully out
    var bow: CGFloat = 0           // lateral bend of the arm, signed (0 = taut straight)
    var wrist: CGFloat = 0         // extra paw rotation at the wrist joint (radians)

    private let pawScale: CGFloat = 0.85

    override var isFlipped: Bool { true }  // y grows downward — natural for reaching down

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(dirtyRect)
        guard armLength > -30 else { return }  // fully tucked away

        ctx.saveGState()
        ctx.translateBy(x: bounds.width / 2, y: -6)   // shoulder, hidden in the notch
        ctx.rotate(by: aim)

        let spine = makeSpine(length: armLength, bow: bow)
        drawArm(ctx, spine: spine, length: armLength)

        ctx.saveGState()
        ctx.translateBy(x: 0, y: armLength)
        ctx.rotate(by: spine.angle(1) + wrist)          // paw follows the limb, plus wrist
        ctx.scaleBy(x: pawScale, y: pawScale)
        let sy = squash, sx = 1 / sqrt(squash)          // squash & stretch, area-preserving
        ctx.scaleBy(x: sx, y: sy)
        drawPaw(ctx)
        ctx.restoreGState()

        ctx.restoreGState()
    }

    private func makeSpine(length: CGFloat, bow: CGFloat) -> Spine {
        let top = CGPoint(x: 0, y: -14)
        let reach = max(length - top.y, 1)
        let bowPx = bow * min(56, max(length, 0) * 0.30)
        return Spine(p0: top,
                     c1: CGPoint(x: bowPx * 0.55, y: top.y + reach * 0.38),
                     c2: CGPoint(x: bowPx, y: top.y + reach * 0.74),
                     p3: CGPoint(x: 0, y: length))
    }

    private func fill(_ ctx: CGContext, _ path: CGPath, from p0: CGPoint, to p1: CGPoint,
                      _ a: NSColor, _ b: NSColor) {
        ctx.saveGState(); ctx.addPath(path); ctx.clip()
        let g = CGGradient(colorsSpace: Theme.space,
                           colors: [a.cgColor, b.cgColor] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(g, start: p0, end: p1,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    /// Plush "sticker" edge: stroke the silhouette first, then paint the gradient
    /// on top — only the outer half of the stroke survives as an outline.
    private func outlinedFill(_ ctx: CGContext, _ path: CGPath, from p0: CGPoint, to p1: CGPoint,
                              _ a: NSColor, _ b: NSColor) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setLineWidth(5)
        ctx.setLineJoin(.round)
        ctx.setStrokeColor(theme.line.cgColor)
        ctx.strokePath()
        ctx.restoreGState()
        fill(ctx, path, from: p0, to: p1, a, b)
    }

    private func drawArm(_ ctx: CGContext, spine: Spine, length: CGFloat) {
        // Ribbon around the spine: shoulder w38 tapering to wrist w28.
        let n = 18
        var left: [CGPoint] = [], right: [CGPoint] = []
        for i in 0...n {
            let t = CGFloat(i) / CGFloat(n)
            let p = spine.point(t)
            let d = spine.tangent(t)
            let dl = max(hypot(d.x, d.y), 0.001)
            let nx = -d.y / dl, ny = d.x / dl
            let hw = (38 - 10 * t) / 2
            left.append(CGPoint(x: p.x + nx * hw, y: p.y + ny * hw))
            right.append(CGPoint(x: p.x - nx * hw, y: p.y - ny * hw))
        }
        let path = CGMutablePath()
        path.move(to: left[0])
        for p in left.dropFirst() { path.addLine(to: p) }
        for p in right.reversed() { path.addLine(to: p) }
        path.closeSubpath()
        outlinedFill(ctx, path, from: spine.p0, to: spine.p3, theme.armTop, theme.armBot)

        // Tabby rings, riding the spine so they curve with the limb.
        if theme.stripes && length > 90 {
            ctx.saveGState(); ctx.addPath(path); ctx.clip()
            theme.stripe.setFill()
            for t in [0.58, 0.78] as [CGFloat] {
                let p = spine.point(t)
                ctx.saveGState()
                ctx.translateBy(x: p.x, y: p.y)
                ctx.rotate(by: spine.angle(t))
                ctx.addPath(CGPath(roundedRect: CGRect(x: -22, y: -5, width: 44, height: 10),
                                   cornerWidth: 5, cornerHeight: 5, transform: nil))
                ctx.fillPath()
                ctx.restoreGState()
            }
            ctx.restoreGState()
        }
    }

    private func drawPaw(_ ctx: CGContext) {
        let toeXs: [CGFloat] = [-24, -8, 8, 24]
        func isMid(_ i: Int) -> Bool { i == 1 || i == 2 }

        // ---- Silhouette: chubby palm + 4 toes + fluffy wrist cuff, one gradient fill.
        let sil = CGMutablePath()
        sil.addEllipse(in: CGRect(x: -38, y: -36, width: 76, height: 70))              // palm
        for (i, x) in toeXs.enumerated() {
            let h: CGFloat = isMid(i) ? 30 : 27                                        // middle toes a hair longer
            let bottom: CGFloat = isMid(i) ? 44 : 40
            sil.addEllipse(in: CGRect(x: x - 10, y: bottom - h, width: 20, height: h))
        }
        for x in [-20, 0, 20] as [CGFloat] {                                           // wrist fluff scallops
            sil.addEllipse(in: CGRect(x: x - 12, y: -46, width: 24, height: 24))
        }
        outlinedFill(ctx, sil, from: CGPoint(x: 0, y: -46), to: CGPoint(x: 0, y: 44),
                     theme.pawTop, theme.pawBot)

        // ---- Claws slide out over the toe tips on the grab.
        if claw > 0.02 {
            let len = 16 * claw
            theme.claw.setFill()
            for (i, x) in toeXs.enumerated() {
                let base: CGFloat = isMid(i) ? 37 : 33
                let cl = CGMutablePath()
                cl.move(to: CGPoint(x: x - 4, y: base))
                cl.addQuadCurve(to: CGPoint(x: x + 1.4, y: base + len),
                                control: CGPoint(x: x - 2.8, y: base + len * 0.7))
                cl.addQuadCurve(to: CGPoint(x: x + 4, y: base),
                                control: CGPoint(x: x + 3.2, y: base + len * 0.45))
                cl.closeSubpath()
                ctx.addPath(cl); ctx.fillPath()
            }
        }

        // ---- Toe separation lines, so the toes read even without claws.
        ctx.saveGState()
        ctx.setStrokeColor(theme.line.withAlphaComponent(0.45).cgColor)
        ctx.setLineWidth(2.5)
        ctx.setLineCap(.round)
        for x in [-16, 0, 16] as [CGFloat] {
            ctx.move(to: CGPoint(x: x, y: x == 0 ? 42 : 39))
            ctx.addLine(to: CGPoint(x: x, y: 28))
        }
        ctx.strokePath()
        ctx.restoreGState()

        // ---- Beans: heart-shaped center pad + 4 toe beans.
        beanFill(ctx, heartPath(center: CGPoint(x: 0, y: 2), w: 30, h: 26))
        for (i, x) in toeXs.enumerated() {
            let y: CGFloat = isMid(i) ? 20 : 17
            beanFill(ctx, CGPath(ellipseIn: CGRect(x: x - 5.5, y: y, width: 11, height: 12),
                                 transform: nil))
        }

        // ---- Sparkle on the heart pad + top shine.
        ctx.addPath(CGPath(ellipseIn: CGRect(x: -9, y: -6, width: 7, height: 5), transform: nil))
        Theme.sparkle.setFill(); ctx.fillPath()
        ctx.addPath(CGPath(ellipseIn: CGRect(x: -20, y: -30, width: 40, height: 16), transform: nil))
        Theme.shine.setFill(); ctx.fillPath()
    }

    /// Upside-down heart (point toward the toes) — the classic cute center pad.
    private func heartPath(center: CGPoint, w: CGFloat, h: CGFloat) -> CGPath {
        let p = CGMutablePath()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: center.x + x * w, y: center.y + y * h)
        }
        p.move(to: pt(0, 0.45))                                     // bottom point
        p.addCurve(to: pt(-0.5, -0.15), control1: pt(-0.45, 0.25), control2: pt(-0.5, 0.05))
        p.addCurve(to: pt(0, -0.25), control1: pt(-0.5, -0.5), control2: pt(-0.12, -0.55))
        p.addCurve(to: pt(0.5, -0.15), control1: pt(0.12, -0.55), control2: pt(0.5, -0.5))
        p.addCurve(to: pt(0, 0.45), control1: pt(0.5, 0.05), control2: pt(0.45, 0.25))
        p.closeSubpath()
        return p
    }

    private func beanFill(_ ctx: CGContext, _ path: CGPath) {
        let box = path.boundingBox
        fill(ctx, path, from: CGPoint(x: 0, y: box.minY), to: CGPoint(x: 0, y: box.maxY),
             theme.beanHi, theme.bean)
    }
}

// MARK: - Poses & keyframed moves

struct PawPose {
    var arm: CGFloat
    var aim: CGFloat
    var squash: CGFloat
    var claw: CGFloat
    var bow: CGFloat
    var wrist: CGFloat

    static let hidden = PawPose(arm: -80, aim: 0, squash: 1, claw: 0, bow: 0, wrist: 0)

    static func lerp(_ a: PawPose, _ b: PawPose, _ t: Double) -> PawPose {
        PawPose(arm: Ease.lerp(a.arm, b.arm, t),
                aim: Ease.lerp(a.aim, b.aim, t),
                squash: Ease.lerp(a.squash, b.squash, t),
                claw: Ease.lerp(a.claw, b.claw, t),
                bow: Ease.lerp(a.bow, b.bow, t),
                wrist: Ease.lerp(a.wrist, b.wrist, t))
    }
}

private struct Segment {
    let to: PawPose
    let duration: TimeInterval
    let ease: (Double) -> Double
}

/// Terse pose constructor for choreography.
private func P(_ arm: CGFloat, _ aim: CGFloat, _ squash: CGFloat, _ claw: CGFloat,
               bow: CGFloat = 0, wrist: CGFloat = 0) -> PawPose {
    PawPose(arm: arm, aim: aim, squash: squash, claw: claw, bow: bow, wrist: wrist)
}

// MARK: - Motion flavors

/// The paw's motion personality — same choreography, different physics.
struct Flavor {
    let stretch: CGFloat   // lunge stretch (squash-and-stretch amplitude)
    let squish: CGFloat    // clench squash
    let pop: Double        // outBack overshoot on strikes
    let strike: Double     // speed multiplier for fast segments (higher = snappier)
    let laze: Double       // speed multiplier for slow segments (lower = lazier)
    let bow: CGFloat       // how much the limb bows

    /// Real-cat energy: lazy wind-ups, lightning strikes, supple limb.
    static let feline = Flavor(stretch: 1.12, squish: 0.88, pop: 1.9, strike: 1.35, laze: 0.75, bow: 1.0)
    /// Crisp video-game timing, moderate bend.
    static let arcade = Flavor(stretch: 1.22, squish: 0.84, pop: 2.3, strike: 1.0, laze: 1.0, bow: 0.55)
    /// Rubber-hose cartoon: huge stretch, wild overshoot.
    static let toon   = Flavor(stretch: 1.45, squish: 0.70, pop: 3.4, strike: 0.9, laze: 1.05, bow: 0.75)

    static func named(_ s: String?) -> Flavor {
        switch s {
        case "arcade": return .arcade
        case "toon":   return .toon
        default:       return .feline
        }
    }
}

// MARK: - The paw's brain (picks a move, plays it back)

final class PawController {
    let view: PawView
    var flavor: Flavor = .feline
    private var pose = PawPose.hidden
    private var segments: [Segment] = []
    private var segStart = PawPose.hidden
    private var index = 0
    private var t: TimeInterval = 0

    // Short rest after a move so rapid double-clicks can't retrigger it.
    private let cooldownDuration: TimeInterval = 1.0
    private var cooldown: TimeInterval = 0

    // Rare unprompted stretch, because cats do what they want.
    var idlePeeksEnabled = true
    private var idleClock: TimeInterval = 0
    private var nextIdlePeek: TimeInterval = .random(in: 240...540)

    init(view: PawView) { self.view = view }

    var canSnatch: Bool { segments.isEmpty && cooldown <= 0 }

    /// Begin a move aimed at a point given in the view's coordinate space.
    /// Which move is up to the cat.
    func snatch(toViewPoint p: CGPoint) {
        guard canSnatch else { return }
        let dx = p.x - view.bounds.width / 2
        let dy = max(20, p.y + 6)                        // stay in the downward hemisphere
        let dist = min(max(hypot(dx, dy), 90), view.bounds.height - 40)
        let aim = max(-1.15, min(1.15, atan2(-dx, dy)))

        let roll = Double.random(in: 0..<1)
        if roll < 0.30      { play(snatchMove(dist: dist, aim: aim), tempo: .random(in: 0.85...1.2)) }
        else if roll < 0.45 { play(blitzMove(dist: dist, aim: aim)) }
        else if roll < 0.65 { play(sneakMove(dist: dist, aim: aim)) }
        else if roll < 0.85 { play(bapMove(dist: dist, aim: aim), tempo: .random(in: 0.85...1.15)) }
        else if roll < 0.93 { play(shyPeekMove(aim: aim), tempo: .random(in: 0.8...1.3)) }
        else                { play(hintMove(aim: aim), tempo: .random(in: 0.7...1.4)) }
    }

    // ---- Choreography -----------------------------------------------------
    // Conventions: `b` = signed bow (elbow flares away from the reach side),
    // `w` = wrist-flick direction, both scaled by the flavor. Fast segments
    // divide by flavor.strike, slow ones by flavor.laze.

    private func sides(_ aim: CGFloat) -> (b: CGFloat, w: CGFloat) {
        let s: CGFloat = aim >= 0 ? 1 : -1
        return (flavor.bow * s, s)
    }

    /// Classic: pop out, coil up, LUNGE taut with claws, clench, yoink back.
    private func snatchMove(dist: CGFloat, aim: CGFloat) -> [Segment] {
        let f = flavor, (b, w) = sides(aim)
        let d = dist * .random(in: 0.97...1.06)
        return [
            Segment(to: P(30, aim * 0.3, 1.05, 0, bow: 0.5 * b),
                    duration: 0.08 / f.laze, ease: Ease.outCubic),
            Segment(to: P(16, aim * 0.15, 0.92, 0.15, bow: 0.75 * b, wrist: -0.25 * w),   // coil
                    duration: 0.07 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(d, aim, f.stretch, 1, bow: 0.05 * b, wrist: 0.1 * w),           // LUNGE, taut
                    duration: 0.16 / f.strike, ease: { Ease.outBack($0, f.pop) }),
            Segment(to: P(d - 14, aim + 0.06, f.squish, 1, bow: 0.15 * b, wrist: 0.25 * w), // clench
                    duration: 0.06 / f.strike, ease: Ease.outCubic),
            Segment(to: P(d - 10, aim - 0.05, 0.95, 1, bow: 0.2 * b, wrist: 0.1 * w),     // wiggle
                    duration: 0.06 / f.strike, ease: Ease.inOutCubic),
            Segment(to: P(-80, aim * 0.2, 1.06, 0.4, bow: 0.6 * b),                       // yoink!
                    duration: 0.22 / f.strike, ease: Ease.inCubic),
        ]
    }

    /// Lightning: no wind-up at all — taut line out and back in a blink.
    private func blitzMove(dist: CGFloat, aim: CGFloat) -> [Segment] {
        let f = flavor, (b, w) = sides(aim)
        let d = dist * .random(in: 0.98...1.04)
        return [
            Segment(to: P(d, aim, f.stretch + 0.06, 1, wrist: 0.08 * w),
                    duration: 0.11 / f.strike, ease: { Ease.outBack($0, f.pop + 0.3) }),
            Segment(to: P(d - 12, aim + 0.04, f.squish, 1, wrist: 0.2 * w),
                    duration: 0.05 / f.strike, ease: Ease.outCubic),
            Segment(to: P(-80, aim * 0.3, 1.05, 0.3, bow: 0.3 * b),
                    duration: 0.14 / f.strike, ease: Ease.inCubic),
        ]
    }

    /// Stealthy: creeps out slowly like it thinks you can't see it, freezes…
    /// then either explodes into a pounce or thinks better of it and slinks back.
    private func sneakMove(dist: CGFloat, aim: CGFloat) -> [Segment] {
        let f = flavor, (b, w) = sides(aim)
        var move: [Segment] = [
            Segment(to: P(dist * 0.42, aim * 0.7, 1.02, 0, bow: 0.9 * b, wrist: 0.1 * w),
                    duration: 0.65 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(dist * 0.60, aim * 0.9, 1.0, 0, bow: 1.15 * b, wrist: 0.15 * w),
                    duration: 0.55 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(dist * 0.62, aim * 0.92, 1.0, 0.1, bow: 0.95 * b, wrist: -0.15 * w), // …freeze…
                    duration: 0.35 / f.laze, ease: Ease.inOutCubic),
        ]
        if Bool.random() {                                 // POUNCE!
            let d = dist * .random(in: 0.99...1.06)
            move += [
                Segment(to: P(d, aim, f.stretch + 0.04, 1, bow: 0.05 * b, wrist: 0.12 * w),
                        duration: 0.10 / f.strike, ease: { Ease.outBack($0, f.pop + 0.1) }),
                Segment(to: P(d - 14, aim + 0.05, f.squish, 1, bow: 0.12 * b, wrist: 0.25 * w),
                        duration: 0.06 / f.strike, ease: Ease.outCubic),
                Segment(to: P(-80, aim * 0.2, 1.08, 0.4, bow: 0.5 * b),
                        duration: 0.20 / f.strike, ease: Ease.inCubic),
            ]
        } else {                                           // …never mind.
            move += [
                Segment(to: P(dist * 0.58, aim * 0.88, 1.0, 0, bow: 1.1 * b),
                        duration: 0.4 / f.laze, ease: Ease.inOutCubic),
                Segment(to: P(-80, 0, 1, 0, bow: 1.25 * b),
                        duration: 0.9 / f.laze, ease: Ease.inOutCubic),
            ]
        }
        return move
    }

    /// Playful: soft paw (no claws), bats at the cursor twice like it's a toy.
    private func bapMove(dist: CGFloat, aim: CGFloat) -> [Segment] {
        let f = flavor, (b, w) = sides(aim)
        let d = dist * 0.96
        return [
            Segment(to: P(34, aim * 0.4, 1.06, 0, bow: 0.4 * b),
                    duration: 0.08 / f.laze, ease: Ease.outCubic),
            Segment(to: P(d - 26, aim, 1.1, 0, bow: 0.35 * b, wrist: -0.2 * w),
                    duration: 0.13 / f.strike, ease: { Ease.outBack($0, f.pop - 0.4) }),
            Segment(to: P(d, aim + 0.05, 0.88, 0, bow: 0.25 * b, wrist: 0.35 * w),        // bap!
                    duration: 0.07 / f.strike, ease: Ease.outCubic),
            Segment(to: P(d - 30, aim - 0.10, 1.06, 0, bow: 0.5 * b, wrist: -0.25 * w),   // lift, shift
                    duration: 0.10 / f.strike, ease: Ease.inOutCubic),
            Segment(to: P(d + 5, aim - 0.04, 0.87, 0, bow: 0.25 * b, wrist: 0.35 * w),    // bap!!
                    duration: 0.08 / f.strike, ease: Ease.outCubic),
            Segment(to: P(d - 18, aim, 1.02, 0, bow: 0.45 * b),
                    duration: 0.08 / f.strike, ease: Ease.inOutCubic),
            Segment(to: P(-80, 0, 1, 0, bow: 0.6 * b),
                    duration: 0.24 / f.laze, ease: Ease.inOutCubic),
        ]
    }

    /// Timid: pokes out partway, sways curiously, then darts back.
    private func shyPeekMove(aim: CGFloat) -> [Segment] {
        let f = flavor, (b, w) = sides(aim)
        let a = aim * 0.5
        return [
            Segment(to: P(52, a, 1.04, 0, bow: 0.5 * b),
                    duration: 0.14 / f.laze, ease: { Ease.outBack($0, 1.6) }),
            Segment(to: P(56, a + 0.10, 1.0, 0, bow: 0.7 * b, wrist: 0.12 * w),
                    duration: 0.16 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(54, a - 0.12, 1.0, 0, bow: 0.5 * b, wrist: -0.12 * w),
                    duration: 0.18 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(60, a, 1.02, 0, bow: 0.6 * b),
                    duration: 0.12 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(-80, 0, 0.98, 0, bow: 0.3 * b),                                 // nope.
                    duration: 0.15 / f.strike, ease: Ease.inCubic),
        ]
    }

    /// Barely there: just the toes tip out of the notch, a little bob, gone.
    private func hintMove(aim: CGFloat) -> [Segment] {
        let f = flavor, (b, _) = sides(aim)
        let a = aim * 0.3
        return [
            Segment(to: P(24, a, 1.02, 0, bow: 0.25 * b),
                    duration: 0.18 / f.laze, ease: Ease.outCubic),
            Segment(to: P(31, a + 0.05, 1.0, 0, bow: 0.35 * b),
                    duration: 0.12 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(28, a, 1.0, 0, bow: 0.3 * b),                                   // hold the tease
                    duration: 0.25 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(-80, 0, 1, 0),
                    duration: 0.22 / f.laze, ease: Ease.inOutCubic),
        ]
    }

    /// Sleepy: slow unprompted stretch with a lazy claw flex.
    private func idleStretchMove() -> [Segment] {
        let f = flavor
        let a = CGFloat.random(in: -0.25...0.25)
        let b = f.bow * (Bool.random() ? 1 : -1)
        return [
            Segment(to: P(46, a * 0.4, 1.03, 0, bow: 0.8 * b),
                    duration: 0.9 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(60, a, 1.08, 0, bow: 0.3 * b, wrist: 0.1),                      // sloooow stretch
                    duration: 0.7 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(56, -a * 0.6, 1.0, 0, bow: 0.9 * b),
                    duration: 0.8 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(58, -a * 0.6, 1.0, 0.5, bow: 0.9 * b, wrist: -0.15),            // claw flex
                    duration: 0.5 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(58, -a * 0.6, 1.0, 0, bow: 0.9 * b),
                    duration: 0.4 / f.laze, ease: Ease.inOutCubic),
            Segment(to: P(-80, 0, 1, 0, bow: 0.5 * b),
                    duration: 0.8 / f.laze, ease: Ease.inOutCubic),
        ]
    }

    // ---- Playback ---------------------------------------------------------

    /// tempo > 1 plays the move faster, < 1 slower — so even the same move
    /// never runs at quite the same speed twice.
    private func play(_ move: [Segment], tempo: Double = 1) {
        segments = move.map {
            Segment(to: $0.to, duration: $0.duration / tempo, ease: $0.ease)
        }
        segStart = pose
        index = 0
        t = 0
    }

    func tick(_ dt: TimeInterval) {
        guard !segments.isEmpty else {
            if cooldown > 0 { cooldown = max(0, cooldown - dt) }
            idleClock += dt
            if idlePeeksEnabled && cooldown <= 0 && idleClock >= nextIdlePeek {
                idleClock = 0
                nextIdlePeek = .random(in: 240...540)
                play(idleStretchMove())
            }
            return
        }
        t += dt
        while t >= segments[index].duration {
            t -= segments[index].duration
            segStart = segments[index].to
            pose = segStart
            index += 1
            if index >= segments.count {
                segments = []
                index = 0
                pose = .hidden
                apply()
                cooldown = cooldownDuration
                idleClock = 0
                return
            }
        }
        let seg = segments[index]
        pose = PawPose.lerp(segStart, seg.to, seg.ease(t / seg.duration))
        apply()
    }

    private func apply() {
        view.armLength = pose.arm
        view.aim = pose.aim
        view.squash = pose.squash
        view.claw = pose.claw
        view.bow = pose.bow
        view.wrist = pose.wrist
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
        let env = ProcessInfo.processInfo.environment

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
        paw.theme = Theme.named(env["CATPAW_STYLE"])
        window.contentView = paw
        window.orderFrontRegardless()
        controller = PawController(view: paw)
        controller.flavor = Flavor.named(env["CATPAW_FLAVOR"])
        controller.idlePeeksEnabled = env["CATPAW_IDLE"] != "0"

        // Menu-bar control.
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🐾"
        let menu = NSMenu()
        menu.addItem(withTitle: "CatPaw — \(Int(chance * 100))% pounce on double-click",
                     action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        let test = NSMenuItem(title: "Test pounce now", action: #selector(testSnatch), keyEquivalent: "t")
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
    // (name, arm, aim, squash, claw, bow, wrist)
    let poses: [(String, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
        ("peek",   40, 0.18, 1.05, 0.0, 0.35, 0.0),
        ("sneak", 170, 0.55, 1.00, 0.0, 1.00, 0.15),
        ("pounce", 230, -0.30, 1.12, 1.0, -0.06, -0.10),
        ("bap",   195, 0.30, 0.88, 0.0, 0.40, 0.30),
    ]
    let themes: [(String, Theme)] = [("lilac", .lilac), ("socks", .socks), ("ginger", .ginger)]
    let cellW: CGFloat = 280, cellH: CGFloat = 340
    let totalW = cellW * CGFloat(poses.count), totalH = cellH * CGFloat(themes.count)
    let img = NSImage(size: NSSize(width: totalW, height: totalH))
    img.lockFocus()
    Theme.c(0.55, 0.57, 0.62).setFill()
    NSRect(x: 0, y: 0, width: totalW, height: totalH).fill()
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.boldSystemFont(ofSize: 18),
        .foregroundColor: NSColor.white,
    ]
    for (row, (themeName, theme)) in themes.enumerated() {
        let rowY = totalH - CGFloat(row + 1) * cellH
        for (i, p) in poses.enumerated() {
            let v = PawView(frame: NSRect(x: 0, y: 0, width: cellW, height: cellH))
            v.theme = theme
            v.armLength = p.1; v.aim = p.2; v.squash = p.3; v.claw = p.4
            v.bow = p.5; v.wrist = p.6
            let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
            v.cacheDisplay(in: v.bounds, to: rep)
            rep.draw(in: NSRect(x: CGFloat(i) * cellW, y: rowY, width: cellW, height: cellH),
                     from: .zero, operation: .sourceOver, fraction: 1,
                     respectFlipped: true, hints: nil)
            if row == 0 {
                (p.0 as NSString).draw(at: NSPoint(x: CGFloat(i) * cellW + 10, y: totalH - 28),
                                       withAttributes: attrs)
            }
        }
        (themeName as NSString).draw(at: NSPoint(x: 10, y: rowY + cellH - 56), withAttributes: attrs)
    }
    img.unlockFocus()
    let tiff = img.tiffRepresentation!
    let png = NSBitmapImageRep(data: tiff)!.representation(using: .png, properties: [:])!
    let env = ProcessInfo.processInfo.environment["CATPAW_SNAPSHOT"] ?? "1"
    let out = env.contains("/") ? env : NSTemporaryDirectory() + "paw_poses.png"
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
