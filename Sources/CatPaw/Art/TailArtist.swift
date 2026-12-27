import CoreGraphics

enum TailArtist {
    static func shapes(along spine: [(point: CGPoint, heading: Double)], coat: Coat, transform: CGAffineTransform) -> [PawShape] {
        let palette = coat.palette
        let last = CGFloat(spine.count - 1)
        // Slim where it starts, fluffiest past the middle.
        func half(_ s: CGFloat) -> CGFloat { 11 + 6.5 * sin(min(s * 1.15, 1) * .pi * 0.62) }
        func side(_ s: CGFloat, _ across: CGFloat) -> CGPoint {
            let at = min(max(s, 0), 1) * last, i = min(Int(at), spine.count - 2), t = at - CGFloat(i)
            let a = spine[i], b = spine[i + 1]
            let heading = a.heading + (b.heading - a.heading) * t, w = half(s) * across
            return CGPoint(x: a.point.x + (b.point.x - a.point.x) * t + cos(heading) * w,
                           y: a.point.y + (b.point.y - a.point.y) * t - sin(heading) * w)
        }
        var shapes: [PawShape] = []
        func add(_ path: CGPath, _ tint: Tint) {
            var transform = transform
            if let path = path.copy(using: &transform) { shapes.append(PawShape(path: path, tint: tint)) }
        }
        func band(_ from: CGFloat, _ to: CGFloat) -> CGPath {
            let steps = (0...12).map { from + (to - from) * CGFloat($0) / 12 }
            let path = CGMutablePath()
            path.addLines(between: steps.map { side($0, -1) } + steps.reversed().map { side($0, 1) })
            path.closeSubpath()
            return path
        }
        func addEnd(_ from: CGFloat, _ tint: Tint) {
            let tip = spine[spine.count - 1].point, r = half(1)
            add(band(from, 1), tint)
            add(CGPath(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: r * 2, height: r * 2), transform: nil), tint)
        }

        // The tip often has a colour of its own.
        let (start, tip): (CGFloat, Tint) = if let patches = palette.patches { (0.74, patches.dark) }
            else if let stripe = palette.stripe { (0.8, palette.mitten ?? stripe) }
            else { (0.72, palette.mitten ?? palette.fur) }

        // In pieces, so that a tight curl can't cross its own outline. The fur
        // stops under the tip, or it would show as a fringe around it.
        for i in 0..<10 { add(band(start * CGFloat(i) / 10, start * CGFloat(i) / 10 + start * 0.12), palette.fur) }
        if let patches = palette.patches {
            add(band(0.3, 0.5), patches.warm)
        } else if let stripe = palette.stripe {
            for s in [0.3, 0.45, 0.6] as [CGFloat] { add(band(s, s + 0.065), stripe) }
        }
        addEnd(start, tip)
        return shapes
    }
}

extension TailPlayer {
    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        hasLeft ? [] : [Drawing(shapes: look.design?.tail(along: spine, transform: transform)
                                    ?? TailArtist.shapes(along: spine, coat: look.coat, transform: transform), lift: 0.4)]
    }
}
