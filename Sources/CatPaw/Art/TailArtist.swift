import CoreGraphics

enum TailArtist {
    /// Locks of fur along either side, once they stand up.
    private static let locks: CGFloat = 10

    /// From one lock to the next: slowly up toward the tip, and sharply back. No two are alike.
    private static func lock(_ at: CGFloat) -> CGFloat {
        let i = at.rounded(.down), t = at - i
        return (0.78 + 0.22 * sin(i * 2.4)) * (t < 0.8 ? pow(t / 0.8, 1.7) : pow((1 - t) / 0.2, 1.3))
    }

    /// - Parameter puff: how far its fur stands on end.
    static func shapes(along spine: [(point: CGPoint, heading: Double)], puff: Double = 0, coat: Coat, transform: CGAffineTransform) -> [PawShape] {
        let palette = coat.palette, fur = palette.fur
        let length = zip(spine, spine.dropFirst()).reduce(0) { $0 + hypot($1.1.point.x - $1.0.point.x, $1.1.point.y - $1.0.point.y) }
        // Still behind the edge, with no length to put anything on.
        guard length > 1 else { return [] }
        /// Slim where it starts, fluffiest past the middle.
        func half(_ s: CGFloat) -> CGFloat { 11 + 6.5 * sin(min(s * 1.15, 1) * .pi * 0.62) }
        /// Never where it comes out: there is no room for that.
        func raised(_ s: CGFloat) -> CGFloat {
            let t = min(max((s * length - 62) / 60, 0), 1)
            return puff * t * t * (3 - 2 * t)
        }
        var tube = Tube(root: length, end: 0) { distance, across in
            let s = min(max(1 - distance / length, 0), 1), at = s * CGFloat(spine.count - 1), i = min(Int(at), spine.count - 2), t = at - CGFloat(i)
            let a = spine[i], b = spine[i + 1], heading = a.heading + (b.heading - a.heading) * t
            let raised = raised(s), side: CGFloat = across < 0 ? -1 : 1
            var half = half(s) * (1 + 0.6 * raised) * across
            // Only the ends of the hairs: further in, it is as smooth as ever.
            if raised > 0 { half += side * pow(across, 4) * 10 * raised * lock(s * locks + (side < 0 ? 0.5 : 0)) }
            return CGPoint(x: a.point.x + (b.point.x - a.point.x) * t + cos(heading) * half, y: a.point.y + (b.point.y - a.point.y) * t - sin(heading) * half)
        }
        tube.detail = raised(1) > 0 ? 4 : 1
        let (tip, heading) = spine[spine.count - 1], radius = half(1) * (1 + 0.6 * raised(1))
        let cap = CGMutablePath()
        if raised(1) > 0 {
            // The locks go all the way around, away from the middle on either side.
            cap.addLines(between: (0...96).map { i in
                let angle = (CGFloat(i) / 48 - 1) * .pi, r = radius + 9 * raised(1) * (abs(angle) < 1.7 ? lock(2.5 - abs(angle) / 1.7 * 2.5) : 0)
                return CGPoint(x: tip.x + sin(heading + angle) * r, y: tip.y + cos(heading + angle) * r)
            })
            cap.closeSubpath()
        } else {
            cap.addEllipse(in: CGRect(x: tip.x - radius, y: tip.y - radius, width: radius * 2, height: radius * 2))
        }
        // In pieces, so that a tight curl can't cross its own outline.
        let body = (0..<10).map { tube.piece(length * CGFloat($0) / 10, length * (CGFloat($0) / 10 + 0.12)) }
        var sketch = Sketch(transform: transform)
        // The tip often has a colour of its own.
        let (end, tint): (CGFloat, Tint) = if let patches = palette.patches { (0.26, patches.dark) }
            else if let stripe = palette.stripe { (0.2, palette.mitten ?? stripe) }
            else { (0.28, palette.mitten ?? fur) }
        let outline = Sketch.outline / coat.size
        for path in body { sketch.rim(path, fur.outline, by: outline) }
        for path in [tube.piece(0, length * end), cap] { sketch.rim(path, tint.outline, by: outline) }
        for path in body { sketch.add(path, fur) }
        if let patches = palette.patches {
            sketch.add(tube.piece(length * 0.5, length * 0.7), patches.warm)
        } else if let stripe = palette.stripe {
            for s in stride(from: 0.34, to: 0.96, by: 0.15) { sketch.add(tube.piece(length * s, length * (s + 0.065)), stripe) }
        }
        sketch.add(tube.piece(0, length * end), tint)
        sketch.add(cap, tint)
        let dark = Tube.darkSide(in: transform)
        sketch.add(tube.side(dark, inset: 0.32, to: length * end), tint.shade)
        sketch.add(tube.side(dark, inset: 0.32, from: length * end), fur.shade)
        sketch.add(tube.side(-dark, inset: 0.16), fur.light)
        return sketch.shapes
    }
}

extension TailPlayer {
    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        hasLeft ? [] : [Drawing(shapes: TailArtist.shapes(along: spine, puff: puff, coat: look.coat, transform: transform), lift: 0.4)]
    }
}
