import CoreGraphics

enum TailArtist {
    static func shapes(along spine: [(point: CGPoint, heading: Double)], coat: Coat, transform: CGAffineTransform) -> [PawShape] {
        let palette = coat.palette, fur = palette.fur
        let length = zip(spine, spine.dropFirst()).reduce(0) { $0 + hypot($1.1.point.x - $1.0.point.x, $1.1.point.y - $1.0.point.y) }
        // Still behind the edge, with no length to put anything on.
        guard length > 1 else { return [] }
        let tube = Tube(root: length, end: 0) { distance, across in
            let s = min(max(1 - distance / length, 0), 1), at = s * CGFloat(spine.count - 1), i = min(Int(at), spine.count - 2), t = at - CGFloat(i)
            let a = spine[i], b = spine[i + 1], heading = a.heading + (b.heading - a.heading) * t
            // Slim where it starts, fluffiest past the middle.
            let half = (11 + 6.5 * sin(min(s * 1.15, 1) * .pi * 0.62)) * across
            return CGPoint(x: a.point.x + (b.point.x - a.point.x) * t + cos(heading) * half, y: a.point.y + (b.point.y - a.point.y) * t - sin(heading) * half)
        }
        let tip = spine[spine.count - 1].point, left = tube.surface(0, -1), right = tube.surface(0, 1), radius = hypot(right.x - left.x, right.y - left.y) / 2
        let cap = CGPath(ellipseIn: CGRect(x: tip.x - radius, y: tip.y - radius, width: radius * 2, height: radius * 2), transform: nil)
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
        hasLeft ? [] : [Drawing(shapes: TailArtist.shapes(along: spine, coat: look.coat, transform: transform), lift: 0.4)]
    }
}
