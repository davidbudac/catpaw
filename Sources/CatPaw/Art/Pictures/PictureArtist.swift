import CoreGraphics

/// A kitten, photographed.
struct RealKitten: PictureArtist {
    static let name = "real"
    static var cat: PictureCat { .real }
}

/// The lead in an animated film.
struct FilmStar: PictureArtist {
    static let name = "film"
    static var cat: PictureCat { .film }
}

/// Poses a cat made of pictures. What changes shape has a few frames to go
/// through; the eyes are put together on the spot, so that they can look anywhere.
protocol PictureArtist: DesignArtist {
    static var name: String { get }
    static var cat: PictureCat { get }
    init()
}

extension PictureArtist {
    // The arm is as wide as its picture; this only shapes its centreline.
    static var metrics: PawStyle.Metrics { PawStyle.Metrics() }
    static var chin: CGFloat { cat.chin + 6 }
    static var elbowRoom: CGFloat { 15 }
    static func prepare() {
        _ = cat
        PictureThings.prepare()
    }
    static var things: any ThingArtist.Type { PictureThings.self }
    static var portrait: Sprite? { PictureCat.portrait(name) }
    init(colorway: Int) { self.init() }
    private var cat: PictureCat { Self.cat }

    // MARK: Head

    func drawFace(_ head: HeadPose, on canvas: inout Canvas) {
        if head.hangs { canvas.add(cat["neck"]) }
        canvas.add(cat["face"])
        // From pricked to flat.
        let droop = (1 - head.face.ears) / 2
        canvas.add(cat["ear-left"], at: droop)
        canvas.add(cat["ear-right"], at: droop)
        if let gape = head.gape {
            canvas.add(cat["yawn"], at: gape)
        } else if head.showsTongue {
            canvas.add(cat["blep"])
        }
        for (i, eye) in cat.eyes.enumerated() { draw(eye, isLeft: i == 0, head, on: &canvas) }
        if let costume = canvas.costume { canvas.add(cat["hat-\(costume.rawValue)"]) }
    }

    private func draw(_ eye: PictureCat.Eye, isLeft: Bool, _ head: HeadPose, on canvas: inout Canvas) {
        let lids = cat["\(head.isContent ? "content" : "shut")-\(isLeft ? "left" : "right")"]
        guard !head.isShut else { return canvas.add(lids) }
        let open = head.open, wide = 1 + max(open - 1, 0) * 0.35
        let place = CGAffineTransform(translationX: eye.x, y: eye.y)
        // Cross cats lower the inner corners.
        let frown = max(-head.face.ears, 0) * max(1 - open, 0) * (isLeft ? 0.3 : -0.3)
        let xs = eye.opening.map(\.x), corners = (xs.min() ?? -1, xs.max() ?? 1)
        func reach(_ x: CGFloat) -> CGFloat { x / (x < 0 ? corners.0 : corners.1) }
        let edge = eye.opening.map { p in
            // The corners close before the middle does.
            let lid = pow(min(open, 1), 1 + 1.5 * pow(reach(p.x), 4))
            return CGPoint(x: p.x * wide, y: (eye.seam + (p.y - eye.seam) * lid + p.x * frown) * wide)
        }
        let shown = CGPath.polygon(edge).placed(place)

        // Never so far that the iris leaves the opening.
        let roam = eye.iris * 0.3
        let look = place.translatedBy(x: head.gaze.x * roam, y: head.gaze.y * roam * 0.8)
        canvas.add(cat["eyeball"], place.scaledBy(x: eye.iris * wide, y: eye.iris * wide), within: shown)
        canvas.add(cat["iris"], look.scaledBy(x: eye.iris, y: eye.iris), within: shown)
        let pupil = eye.iris * min(eye.pupil * head.face.pupil, 0.9)
        // In bright light, or a bad mood, it narrows to a slit.
        canvas.add(cat["pupil"], look.scaledBy(x: pupil * min(0.55 + 0.45 * head.face.pupil, 1), y: pupil), within: shown)
        if let top = edge.map(\.y).min() {
            canvas.add(cat["shade"], place.scaledBy(x: max(-corners.0, corners.1) * wide, y: max(-top, 1)), within: shown)
        }
        // Reflections stay where the window is, not where the cat looks.
        canvas.add(cat["glint"], place.translatedBy(x: head.gaze.x * roam * 0.25, y: head.gaze.y * roam * 0.25)
            .scaledBy(x: eye.iris, y: eye.iris), within: shown)

        let shutting = min(max((1 - open) / 0.1, 0), 1)
        if shutting > 0, let lids {
            // Everything but the opening. It winds the other way, which makes it a hole.
            let around = CGMutablePath()
            around.addRect(lids.frame)
            around.addPath(eye.isClockwise ? shown.reversed : shown)
            canvas.add(lids, opacity: shutting, within: around)
        }
        if shutting > 0 || wide > 1.01 {
            canvas.add(shown.stroked(0.7), cat.rim)
            // The lashes make the upper lid the heavier one.
            let lashes = zip(eye.opening, edge).filter { $0.0.y < eye.seam }.map(\.1).sorted { $0.x < $1.x }
            canvas.add(.polygon(lashes + lashes.reversed().map { p in
                CGPoint(x: p.x, y: p.y - 1.6 * (1 - pow(reach(p.x / wide), 3)))
            }), cat.rim, place)
        }
    }

    func tongue(toward side: Double, reach: Double, on canvas: inout Canvas) {
        let turn = -side * (0.5 + 0.75 * reach)
        canvas.add(cat["tongue"], CGAffineTransform(translationX: cat.mouth.x, y: cat.mouth.y)
            .rotated(by: turn).scaledBy(x: 1, y: 0.62 + 0.45 * reach))
    }

    // MARK: Paw

    func drawPaw(_ pose: Pose, _ limb: Limb, on canvas: inout Canvas) {
        let paw = limb.pawTransform(pose)
        // A raised paw is closer, and so is the end of the arm it is on.
        let near = hypot(paw.a, paw.b)
        func arm(_ strips: [Strip], on canvas: inout Canvas) {
            for strip in strips {
                let back = -Limb.pawLength - strip.end
                let from = limb.surface(at: back + Strip.pitch, across: 0), to = limb.surface(at: back, across: 0)
                guard back < limb.length, max(from.y, to.y) > -30 else { continue }
                let width = 1 + (near - 1) * max(1 - (back + Limb.pawLength) / 90, 0)
                canvas.add(strip.sprite, Self.span(from, to, width: width))
            }
        }
        arm(cat.arm, on: &canvas)
        if canvas.costume == .santa { arm(cat.sleeve, on: &canvas) }

        let splay = min(max(pose.splay, -1.2), 1.3)
        if pose.claws > 0.05 {
            for toe in cat.toes {
                canvas.add(cat["claw"], CGAffineTransform(translationX: toe.x * (1 + 0.1 * splay), y: toe.y)
                    .rotated(by: -toe.angle * (1 + 0.15 * splay)).translatedBy(x: 0, y: 9 * (min(pose.claws, 1.1) - 1)).concatenating(paw))
            }
        }
        canvas.add(cat[canvas.palmDown ? "paw-back" : "paw"], at: (splay + 1.2) / 2.5, paw)
    }

    func drawPrint(on canvas: inout Canvas) {
        let toe = CGPath.ellipse(0, 0, 7, 8.5)
        for spot in cat.toes {
            canvas.add(toe, cat.print, CGAffineTransform(translationX: spot.x - sin(spot.angle) * 12, y: spot.y - cos(spot.angle) * 12)
                .rotated(by: -spot.angle))
        }
        let pad = CGMutablePath()
        pad.move(to: CGPoint(x: -23, y: 4))
        for (end, from, to) in [((0, -17), (-23, -8), (-12, -17)), ((23, 4), (12, -17), (23, -8)), ((7, 11), (23, 15), (12, 16)),
                                ((-7, 11), (3, 8), (-3, 8)), ((-23, 4), (-12, 16), (-23, 15))] as [((CGFloat, CGFloat), (CGFloat, CGFloat), (CGFloat, CGFloat))] {
            pad.addCurve(to: CGPoint(x: end.0, y: end.1), control1: CGPoint(x: from.0, y: from.1), control2: CGPoint(x: to.0, y: to.1))
        }
        canvas.add(pad, cat.print)
    }

    // MARK: Tail

    func drawTail(_ tail: TailLine, on canvas: inout Canvas) {
        guard let whole = cat["tail"], let tip = tail.spine.last else { return }
        let length = tail.length
        guard length > 1 else { return }
        // Pulled beyond its length, it stretches.
        let stretch = max(length / -whole.frame.minY, 1)
        func point(_ back: CGFloat) -> CGPoint {
            // The very end sticks out past the last point of the line.
            back >= 0 ? tail.at(1 - back / length)
                : CGPoint(x: tip.point.x - sin(tip.heading) * back, y: tip.point.y - cos(tip.heading) * back)
        }
        for strip in cat.tail {
            let back = -strip.end * stretch
            guard back < length else { continue }
            let from = point(back + Strip.pitch * stretch), to = point(back)
            if max(from.y, to.y) > -30 { canvas.add(strip.sprite, Self.span(from, to)) }
        }
    }

    /// Stretches a strip between two points; it hangs from the first.
    private static func span(_ from: CGPoint, _ to: CGPoint, width: CGFloat = 1) -> CGAffineTransform {
        let distance = max(hypot(to.x - from.x, to.y - from.y), 0.01)
        return CGAffineTransform(translationX: to.x, y: to.y).rotated(by: -atan2(to.x - from.x, to.y - from.y))
            .scaledBy(x: width, y: distance / Strip.pitch)
    }
}

private extension PictureCat.Eye {
    var isClockwise: Bool {
        zip(opening, opening.dropFirst() + opening.prefix(1)).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y } > 0
    }
}

private extension CGPath {
    /// The same outline, drawn the other way around.
    var reversed: CGPath {
        var points: [CGPoint] = []
        applyWithBlock { if $0.pointee.type != .closeSubpath { points.append($0.pointee.points[0]) } }
        return .polygon(points.reversed())
    }
}
