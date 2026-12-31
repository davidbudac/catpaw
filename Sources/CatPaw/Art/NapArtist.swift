import CoreGraphics
import simd

/// Draws a whole cat, back to front, whichever way it stands.
struct NapArtist {
    private let cat: Napper, look: Look
    private let pose: Posture, bones: Skeleton
    private let palette: Coat.Palette, fur: Tint, edge: Tint

    private init(_ cat: Napper, _ look: Look) {
        (self.cat, self.look) = (cat, look)
        (pose, bones) = (cat.posture, cat.bones)
        palette = look.coat.palette
        fur = palette.fur
        edge = fur.outline
    }

    /// How much higher it lies on a cushion.
    static let cushionHeight = 15.0
    /// How far its floor is above the edge of the screen: whatever is nearer to you is lower. A cushion lies right on it.
    static func floor(onCushion: Bool) -> Double { onCushion ? 14 : 29 }

    static func drawings(of cat: Napper, _ look: Look, onCushion: Bool, in transform: CGAffineTransform) -> [Drawing] {
        guard !cat.hasLeft else { return [] }
        let pose = cat.posture, low = cat.feet.map(\.at.y).min()! - Nap.pawHeight
        // How much of its weight is on whatever it is on.
        let weight = pose[.y] > 12 ? min(max(1 - low / 70, 0), 1) : 0
        let press = onCushion ? weight * Space.smooth((cat.sinceLanding + 0.14) * 9) * (1 + 0.5 * cat.wobble) : 0
        let rise = onCushion ? cushionHeight * Space.smooth(1 + pose[.y] / 60) - 4 * press : 0
        let artist = NapArtist(cat, look)
        var layers = Layers(transform: CGAffineTransform(translationX: 0, y: -rise).concatenating(transform))
        if !onCushion, weight > 0 { artist.shadow(weight, &layers) }
        artist.body(&layers)
        artist.dust(&layers)
        artist.dreams(&layers)
        guard onCushion else { return layers.drawings }
        let cushion = Cushion(press: press)
        let place = CGAffineTransform(translationX: 0, y: 60 * (1 - cat.presence) + 11).concatenating(transform)
        return cushion.back(in: place) + layers.drawings + cushion.front(in: place)
    }

    // MARK: Back to front

    private func body(_ layers: inout Layers) {
        let middle = bones.back(0.5), isAway = cos(bones.chest) < -0.12, head = Space.flat(bones.head)
        let headPlace = CGAffineTransform(translationX: head.x, y: head.y).rotated(by: cat.face.tilt)
        let legs = (0..<4).map { i -> Leg in
            let root = (i < 2 ? bones.shoulders : bones.hips)[i % 2], foot = cat.feet[i]
            return Leg(root: root, foot: foot, turn: i < 2 ? bones.chest : pose[.turn], isHind: i > 1,
                       near: root.z * 0.4 + foot.at.z * 0.6 - middle.z + (i < 2 ? pose[.armsUp] * 60 : 0))
        }.sorted { $0.near < $1.near }
        let far = legs.filter { $0.near <= 0 }, near = legs.filter { $0.near > 0 }

        // The tail goes around the body: some of it is behind, the rest in front.
        let n = cat.tail.count - 1
        let isInFront = cat.tail.enumerated().map { i, p in p.z - middle.z > Space.mix(4, 14, Double(i) / Double(n)) }
        var cut = isInFront.firstIndex(of: true)
        if !isInFront[n] { cut = isInFront[0] ? 0 : nil }
        let from = cut.map { Double($0) / Double(n) }

        if cut != 0 { tail(from: 0, to: min((from ?? 1) + 0.12, 1), &layers) }
        if isAway { FaceArtist.turned(cat.face, coat: look.coat, costume: look.costume, at: headPlace, &layers) }
        for leg in far { draw(leg, nil, &layers) }
        torso(under: isAway ? nil : head, &layers)
        let isOver = pose[.armsOver] > 0.5
        if !isOver { for leg in near { draw(leg, nil, &layers) } }
        if let from, pose[.tailOver] < 0.5 { tail(from: from, to: 1, &layers) }
        if isOver { for leg in near { draw(leg, .arm, &layers) } }
        if !isAway { FaceArtist.turned(cat.face, coat: look.coat, costume: look.costume, at: headPlace, &layers) }
        if isOver { for leg in near { draw(leg, .paw, &layers) } }
        if let from, pose[.tailOver] >= 0.5 { tail(from: from, to: 1, &layers) }
    }

    private func torso(under head: SIMD2<Double>?, _ layers: inout Layers) {
        // Squashed by its own weight, it is wider.
        let flat = pose[.flat], wide = 1 + (1 - flat) * 0.5
        var heap = Heap(squash: flat / wide)
        func add(_ p: SIMD3<Double>, _ r: Double) {
            // The floor doesn't give.
            let at = Space.flat(p), floor = Space.flat(SIMD3(p.x, 0, p.z)).y + 12
            heap.add(SIMD2(at.x, pose[.y] > 20 ? min(at.y, floor - r * flat) : at.y), r * wide)
        }
        for i in 0...18 { add(bones.back(Double(i) / 18), bones.radius(Double(i) / 18)) }
        for thigh in bones.thighs { add(thigh, pose[.thigh]) }
        let outline = heap.outline()
        layers.add { $0.add(path(heap.outline(grownBy: Sketch.outline)), edge) }
        layers.fill(path(outline), fur) { sketch in
            patches(&sketch)
            stripes(&sketch)
            bib(&sketch)
            sketch.add(everythingBut(outline, movedBy: -6, -11), fur.shade)
            sketch.add(everythingBut(outline, movedBy: 4, 7), fur.light)
            // What the head keeps the light from.
            if let head { sketch.add(path(oval(head + SIMD2(5, 13), 70, 54, turned: cat.face.tilt)), fur.shade) }
            thighs(&sketch, wide * pose[.thigh])
        }
    }

    /// The blotches of a calico, with fur for edges.
    private func patches(_ sketch: inout Sketch) {
        guard let (warm, dark) = palette.patches else { return }
        for (s, around, long, broad, tint) in [(0.32, 0.35, 34, 31, dark), (0.8, -0.8, 21, 25, warm), (-0.12, -0.75, 25, 30, warm), (-0.1, 1.2, 26, 24, warm),
                                              (0.72, 1.7, 18, 20, warm)] as [(Double, Double, Double, Double, Tint)] {
            let spot = bones.fur(s, around), shows = Space.smooth((spot.faces + 0.3) * 4)
            guard shows > 0.02 else { continue }
            let along = Space.flat(bones.back(min(s + 0.1, 1))) - Space.flat(bones.back(max(s - 0.1, 0))), turn = atan2(along.y, along.x)
            let at = Space.flat(spot.point), r = broad * (0.35 + 0.65 * max(spot.faces, 0)), tint = tint.faded(to: shows)
            sketch.add(path(oval(at, long, r, turned: turn)), tint)
            guard shows > 0.98 else { continue }
            for step in [-0.6, 0, 0.6] {
                let place = CGAffineTransform(translationX: at.x, y: at.y).rotated(by: turn).translatedBy(x: long * step, y: -r * 0.85)
                sketch.add(tuft(length: 9, width: 17, bend: 3), tint, place)
            }
        }
    }

    /// From the back down each side, as far as it can be seen.
    private func stripes(_ sketch: inout Sketch) {
        guard let stripe = palette.stripe else { return }
        for i in 0..<8 {
            for side in [-1.0, 1] {
                var line: Ring = [], halves: [Double] = []
                for j in 0...16 {
                    let t = Double(j) / 16, p = bones.fur(-0.2 + Double(i) * 0.163 + 0.05 * t * t, side * t * (i % 2 == 1 ? 1.75 : 2.1))
                    guard p.faces > -0.12 else { if line.isEmpty { continue } else { break } }
                    line.append(Space.flat(p.point))
                    halves.append(5.6 * (1 - t * t * 0.98).squareRoot())
                }
                if line.count > 2 { sketch.add(path(Hose(line) { halves[$0] }.outline), stripe) }
            }
        }
    }

    /// Paler underneath, or white.
    private func bib(_ sketch: inout Sketch) {
        let shows = Space.smooth((bones.fur(0.78, .pi).faces + 0.35) * 2.4)
        guard shows > 0.02 else { return }
        let tint = palette.mitten.flatMap { $0.isDark ? nil : $0 } ?? fur.lightened(by: fur.isDark ? 0.1 : 0.42)
        let ring = (0..<40).map { i -> SIMD2<Double> in
            let a = Double(i) / 40 * 2 * .pi, w = 1 + 0.09 * (i % 4 < 2 ? 1.0 : -1)
            return Space.flat(bones.fur(0.78 + cos(a) * 0.46 * w, .pi + sin(a) * 0.85 * w).point)
        }
        sketch.add(path(ring), tint.faded(to: shows))
    }

    private func thighs(_ sketch: inout Sketch, _ r: Double) {
        let ahead = Space.ahead(pose[.turn]), side = Space.aside(pose[.turn]), high = pose[.thigh] * pose[.flat]
        for (thigh, s) in zip(bones.thighs, [-1.0, 1]) {
            let shows = Space.smooth((s * side.z + ahead.z * 0.6 + 0.2) * 2.2)
            guard shows > 0.02 else { continue }
            let p = Space.flat(thigh), middle = atan2(ahead.z * sin(Space.tilt) * 0.6 - 1.1, ahead.x - 0.7 * s * side.x)
            func arc(_ spread: Double, _ off: SIMD2<Double> = .zero) -> Ring {
                (0...22).map { i in
                    let a = middle + (Double(i) / 22 - 0.5) * spread
                    return p + SIMD2(cos(a) * r, sin(a) * high) + off
                }
            }
            sketch.add(path(arc(2.7) + arc(2.7, SIMD2(4, 6)).reversed()), fur.light.faded(to: fur.light.a * shows))
            let pen = Hose(arc(2.7)) { 1.2 * max(sin(.pi * min(max(Double($0) / 22, 0.02), 0.98)), 0).squareRoot() + 0.1 }
            sketch.add(path(pen.outline), (fur.isDark ? fur.lightened(by: 0.3) : edge).faded(to: shows))
        }
    }

    // MARK: Legs

    private struct Leg {
        var root: SIMD3<Double>, foot: Napper.Foot, turn: Double, isHind: Bool
        /// In front of the body, or behind it.
        var near: Double
    }
    private enum Part { case arm, paw }

    /// A paw has toes: they spread when it presses, and close when it is lifted.
    private func draw(_ leg: Leg, _ only: Part?, _ layers: inout Layers) {
        if only != .paw { arm(leg, &layers) }
        if only != .arm { paw(leg, &layers) }
    }

    private func arm(_ leg: Leg, _ layers: inout Layers) {
        let root = leg.root, foot = leg.foot.at, wrist = foot + Space.up(7), reach = simd_length(root - foot)
        guard reach > 12 else { return }
        // It has an elbow, or a knee.
        let bow = min(max(((leg.isHind ? 58 : 66) - reach) * 0.55, 0), leg.isHind ? 14 : 11) * (leg.isHind ? 1 : -1)
        let middle = Space.mix(root, wrist, 0.52) + Space.ahead(leg.turn) * bow, pull = middle * 2 - (root + wrist) * 0.5
        let line = (0...12).map { i -> SIMD2<Double> in
            let t = Double(i) / 12, u = 1 - t
            return Space.flat(root * (u * u) + pull * (2 * u * t) + wrist * (t * t))
        }
        let w = leg.isHind ? 16.5 : 15.5, sleeve = Hose(line) { w * (1.14 - 0.24 * Double($0) / 12) }
        // No line across where it leaves the body.
        if reach > 16 {
            layers.add { sketch in
                for side in [sleeve.left, sleeve.right] { sketch.add(CatPaw.line(side.filter { simd_distance($0, line[0]) > w * 1.5 }), edge) }
            }
        }
        layers.fill(path(sleeve.outline, oval(line[0], w * 1.14, w * 1.14)), fur) { sketch in
            if let stripe = palette.stripe {
                for i in leg.isHind ? [6] : [5, 7] { sketch.add(path(Hose([line[i], line[i] + (line[i + 1] - line[i]) * 0.8]) { _ in 22 }.outline), stripe) }
            }
            sketch.add(sleeve.side(facing: SIMD2(0.91, 0.41), inset: 0.3), fur.shade)
        }
    }

    private func paw(_ leg: Leg, _ layers: inout Layers) {
        let foot = leg.foot, mitten = palette.mitten ?? fur, line = mitten.outline, p = Space.flat(foot.at), ahead = Space.ahead(leg.turn)
        let heel = p + SIMD2(-ahead.x * 2, -1), heelWide = (17 + 2 * abs(ahead.x)) * (1 + 0.05 * foot.splay), heelHigh = 12.5 * (1 - 0.1 * foot.press)
        let spread = (1 + 0.16 * foot.splay) * (1 - 0.25 * foot.curl), far = (12.5 + 2.6 * foot.splay) * (1 - 0.35 * foot.curl)
        let toes = [-1.02, -0.36, 0.36, 1.02].enumerated().map { i, t -> (at: SIMD2<Double>, faces: Double) in
            let a = leg.turn + t * spread
            return (p + SIMD2(ahead.x * 4 + sin(a) * far * 1.05, 3.2 + cos(a) * far * 0.36 - (i == 1 || i == 2 ? 0 : 0.6) + 2.5 * foot.curl), cos(a))
        }
        let toeHigh = 7.9 * (1 - 0.14 * foot.press) - 1.2 * foot.curl
        func shape(_ extra: Double) -> CGPath { path([oval(heel, heelWide + extra, heelHigh + extra)] + toes.map { oval($0.at, 7.7 + extra, toeHigh + extra) }) }
        layers.add { $0.add(shape(Sketch.outline), line) }
        layers.fill(shape(0), mitten) { sketch in
            sketch.add(everythingBut([oval(p + SIMD2(ahead.x * 2, 1), heelWide + 3, heelHigh + 3.5)], movedBy: -2.5, -4), mitten.shade)
            sketch.add(everythingBut([oval(heel, heelWide + 4, heelHigh + 6)], movedBy: 2, 7), mitten.light)
            let crease = mitten.isDark ? mitten.lightened(by: 0.3) : line
            for (a, b) in zip(toes, toes.dropFirst()) {
                let shows = Space.smooth((a.faces + b.faces) * 1.2 + 0.1)
                guard shows > 0.05 else { continue }
                let m = (a.at + b.at) / 2, lean = m.x - p.x
                sketch.add(pen(CGPoint(x: m.x - lean * 0.1, y: m.y - 4.5), CGPoint(x: m.x, y: m.y + 1), CGPoint(x: m.x + lean * 0.06, y: m.y + 7.5), 2), crease.faded(to: shows * 0.85))
            }
        }
    }

    // MARK: Tail

    /// One stretch of it; `from` and `to` are parts of its length.
    private func tail(from: Double, to: Double, _ layers: inout Layers) {
        let all = smooth(cat.tail), n = all.count - 1, first = Int((from * Double(n)).rounded()), last = Int((to * Double(n)).rounded())
        guard last - first > 1 else { return }
        func half(_ i: Int) -> Double {
            let s = Double(i) / Double(n)
            return Napper.tailRadius(s) * (1 + 0.45 * pose[.puff] * Space.smooth((s - 0.25) / 0.4))
        }
        let middle = all[first...last].map(Space.flat), hose = Hose(middle) { half(first + $0) }, isTip = last == n
        let end = middle[middle.count - 1], tipRadius = half(n)
        let (tipFrom, tip) = palette.patches.map { (0.74, $0.dark) } ?? palette.stripe.map { (0.8, palette.mitten ?? $0) } ?? (0.72, palette.mitten ?? fur)
        let change = min(max(Int((tipFrom * Double(n)).rounded()) - first, 0), middle.count - 1)
        // No line across where one stretch ends and the next begins.
        layers.add { sketch in
            for side in [hose.left, hose.right] {
                sketch.add(line(Array(side[...change])), edge)
                sketch.add(line(Array(side[change...])), tip.outline)
            }
            if isTip { sketch.add(path(oval(end, tipRadius + Sketch.outline, tipRadius + Sketch.outline)), tip.outline) }
        }
        layers.fill(path(hose.solid + (isTip ? [oval(end, tipRadius, tipRadius)] : [])), fur) { sketch in
            func band(_ a: Double, _ b: Double, _ tint: Tint) {
                let i = min(max(Int((a * Double(n)).rounded()) - first, 0), middle.count - 1), j = min(max(Int((b * Double(n)).rounded()) - first, 0), middle.count - 1)
                if j > i { sketch.add(path(Hose(Array(middle[i...j])) { half(first + i + $0) + 1.5 }.solid), tint) }
            }
            if let patches = palette.patches {
                band(0.3, 0.52, patches.warm)
            } else if let stripe = palette.stripe {
                for i in 0..<5 { band(0.08 + Double(i) * 0.15, 0.146 + Double(i) * 0.15, stripe) }
            }
            if isTip {
                band(tipFrom, 1, tip)
                sketch.add(path(oval(end, tipRadius + 0.5, tipRadius + 0.5)), tip)
            }
            let light = SIMD2(0.57, 0.82)
            for (part, tint) in [(0...change, fur), (change...(middle.count - 1), tip)] where part.count > 1 {
                let hose = Hose(Array(middle[part])) { half(first + part.lowerBound + $0) }
                sketch.add(hose.side(facing: light, inset: 0.62), tint.shade)
                sketch.add(hose.side(facing: -light, inset: 0.42), tint.light)
            }
        }
    }

    /// More points, on a smooth line through the ones there are.
    private func smooth(_ p: [SIMD3<Double>]) -> [SIMD3<Double>] {
        let last = p.count - 1
        var out: [SIMD3<Double>] = []
        for i in 0..<last {
            let a = p[max(i - 1, 0)], b = p[i], c = p[i + 1], d = p[min(i + 2, last)]
            let k1 = c - a, k2 = a * 2 - b * 5 + c * 4 - d, k3 = b * 3 - a - c * 3 + d
            for j in 0..<3 {
                let t = Double(j) / 3, bend = k1 * t + k2 * (t * t) + k3 * (t * t * t)
                out.append(b + bend * 0.5)
            }
        }
        return out + [p[last]]
    }

    // MARK: Around it

    /// Darkest where it touches the floor.
    private func shadow(_ weight: Double, _ layers: inout Layers) {
        let low = min(max(1 - (pose[.y] - 40) / 60, 0.45), 1), middle = bones.back(0.5)
        layers.add { sketch in
            func spot(_ p: SIMD3<Double>, _ rx: Double, _ ry: Double, _ strength: Double) {
                if strength > 0.002 { sketch.add(path(oval(Space.flat(SIMD3(p.x, 0, p.z)) + SIMD2(0, 3), rx, ry)), Tint(0x2A1236).faded(to: strength)) }
            }
            for s in [0.1, 0.5, 0.9] { spot(bones.back(s), bones.radius(s) * 1.16, 13, 0.085 * weight * low) }
            spot(middle, pose[.length] * 0.45 + 34, 15, 0.09 * weight)
            for foot in cat.feet { spot(foot.at, 20, 6.5, 0.2 * min(max(1 - (foot.at.y - Nap.pawHeight) / 26, 0), 1)) }
        }
    }

    private func dust(_ layers: inout Layers) {
        let u = cat.sinceLanding / 0.6
        guard u > 0, u < 1 else { return }
        let x = bones.back(0.5).x
        layers.add(opacity: 0.7 * (1 - u)) { sketch in
            for side in [-1.0, 1] {
                for i in 0..<3 {
                    let k = Double(i), at = SIMD2(x + side * (62 + (14 + k * 9) * u.squareRoot()), 8 - k * 4 * u), r = 3 + 4 * u.squareRoot() - k * 0.7
                    sketch.add(path(oval(at, r + 0.6, r + 0.6)), Tint(0xCDB9C4))
                    sketch.add(path(oval(at, r - 0.6, r - 0.6)), Tint(0xFFFAF0))
                }
            }
        }
    }

    /// Letters on their way up, or hearts.
    private func dreams(_ layers: inout Layers) {
        let head = Space.flat(bones.head)
        if cat.isPurring {
            for i in 0..<2 {
                let u = (cat.time * 0.7 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                let at = CGPoint(x: head.x + 40 + 7 * sin(u * 6 + Double(i) * 2) + Double(i) * 14, y: head.y - 60 - 50 * u)
                layers.add(opacity: min(u / 0.1, (1 - u) / 0.4, 0.99)) { sketch in
                    if let heart = FaceArtist.heart(at: at, size: 1, transform: .identity) { sketch.add(heart.path, heart.tint) }
                }
            }
            return
        }
        for i in 0..<3 {
            let age = cat.slept - Double(i) * 1.5
            guard age > 0 else { continue }
            let u = age.truncatingRemainder(dividingBy: 4.5) / 4.5, size = 0.8 + 0.9 * u
            let place = CGAffineTransform(translationX: head.x - (look.costume == nil ? 42 : 64) - 26 * u + 6 * sin(u * 7), y: head.y - 74 - 66 * u).rotated(by: 0.14 * sin(u * 6) - 0.18).scaledBy(x: size, y: size)
            layers.add(at: place, opacity: min(u / 0.15, (1 - u) / 0.35, 0.99)) { sketch in
                sketch.add(FaceArtist.stroke(Self.letter, 7.4), Tint(0x4E193B))
                sketch.add(FaceArtist.stroke(Self.letter, 3.8), Tint(0xFFFAF0))
            }
        }
    }

    private static let letter: CGPath = {
        let path = CGMutablePath()
        path.addLines(between: [CGPoint(x: -5, y: -6), CGPoint(x: 5, y: -6), CGPoint(x: -5, y: 6), CGPoint(x: 5.5, y: 6)])
        return path
    }()
}

/// Something soft. Its near half comes up a little in front of whoever lies on it.
private struct Cushion {
    let press: Double
    private static let cloth = Tint(0x8F7BB8), middle = 8.0
    private var half: Double { 160 + 4 * press }
    private var top: Double { 5 * press - 20 }

    /// A loop through four curves.
    private func loop(_ start: SIMD2<Double>, _ curves: [(SIMD2<Double>, SIMD2<Double>, SIMD2<Double>)]) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(start))
        for (a, b, end) in curves { path.addCurve(to: CGPoint(end), control1: CGPoint(a), control2: CGPoint(b)) }
        path.closeSubpath()
        return path
    }

    /// The bottom of both halves, from right to left.
    private var under: [(SIMD2<Double>, SIMD2<Double>, SIMD2<Double>)] {
        let x = Self.middle, w = half
        return [(SIMD2(x + w, 2), SIMD2(x + w * 0.8, 1), SIMD2(x, 1)), (SIMD2(x - w * 0.8, 1), SIMD2(x - w, 2), SIMD2(x - w, -14))]
    }

    func back(in transform: CGAffineTransform) -> [Drawing] {
        let x = Self.middle, w = half, high = top - 13, cloth = Self.cloth
        let base = loop(SIMD2(x - w, -14), [(SIMD2(x - w - 2, -30), SIMD2(x - w * 0.8, high), SIMD2(x, high)), (SIMD2(x + w * 0.8, high), SIMD2(x + w + 2, -30), SIMD2(x + w, -14))] + under)
        var layers = Layers(transform: transform)
        layers.add { sketch in
            sketch.add(path(oval(SIMD2(x, 1), w + 8, 8)), Tint(0x2A1236).faded(to: 0.2))
            sketch.rim(base, cloth.outline)
        }
        layers.fill(base, cloth) { sketch in
            sketch.add(path(oval(SIMD2(x, top), w * 0.93, 15)), cloth.lightened(by: 0.16))
            sketch.add(path(oval(SIMD2(x, top + 2), w * 0.72, 10)), Tint(0x2A1236).faded(to: 0.12 * press))
        }
        return layers.drawings
    }

    func front(in transform: CGAffineTransform) -> [Drawing] {
        let x = Self.middle, w = half, cloth = Self.cloth
        let lip = loop(SIMD2(x - w, -14), [(SIMD2(x - w * 0.86, -9), SIMD2(x - w * 0.55, -8), SIMD2(x, -8)), (SIMD2(x + w * 0.55, -8), SIMD2(x + w * 0.86, -9), SIMD2(x + w, -14))] + under)
        var layers = Layers(transform: transform)
        layers.add { $0.rim(lip, cloth.outline) }
        layers.fill(lip, cloth) { sketch in
            let rows = (0...8).map { Double($0) - 4 }
            sketch.add(path([SIMD2(x - w, -4), SIMD2(x, -2), SIMD2(x + w, -8), SIMD2(x + w + 4, 6), SIMD2(x - w - 4, 6)]), cloth.shade)
            sketch.add(path([SIMD2(x - w, -16), SIMD2(x, -11), SIMD2(x + w, -16), SIMD2(x + w * 0.8, -7.5), SIMD2(x, -5.8), SIMD2(x - w * 0.8, -7.5)]), cloth.light)
            for i in rows {
                sketch.add(pen(CGPoint(x: x + i * w * 0.2, y: -9), CGPoint(x: x + i * w * 0.205, y: -5), CGPoint(x: x + i * w * 0.21, y: -2), 1.8), cloth.outline.faded(to: 0.5))
            }
        }
        return layers.drawings
    }
}
