import CoreGraphics
import simd

enum YarnArtist {
    static let tints = [Tint(0xE8657A), Tint(0xF0A63C), Tint(0x3FA7A0), Tint(0x8A74C9)]

    /// Which way each bundle of strands is wound, and how far from the middle.
    private static let windings: [(axis: SIMD3<Double>, offsets: [Double])] = [
        (simd_normalize(SIMD3(1, 0.25, 0.1)), [-0.72, -0.45, -0.15, 0.15, 0.45, 0.72]),
        (simd_normalize(SIMD3(-0.2, 1, 0.55)), [-0.5, -0.2, 0.1, 0.4]),
        (simd_normalize(SIMD3(0.35, -0.5, 1)), [-0.3, 0, 0.3]),
    ]

    static func ball(at center: CGPoint, radius: Double, squash: SIMD2<Double> = .zero, turn: simd_quatd, tint: Tint, transform: CGAffineTransform) -> [PawShape] {
        // Longer one way is narrower the other: there is as much yarn as before.
        let s = simd_length(squash), long = cosh(s), slant = s > 1e-6 ? squash * (sinh(s) / s) : .zero
        var place = CGAffineTransform(a: long + slant.x, b: slant.y, c: slant.y, d: long - slant.x, tx: center.x, ty: center.y).concatenating(transform)
        var shapes: [PawShape] = []
        func add(_ path: CGPath, _ tint: Tint) {
            if let path = path.copy(using: &place) { shapes.append(PawShape(path: path, tint: tint)) }
        }
        func disc(_ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2), transform: nil) }
        add(disc(radius + 1), tint.outline)
        add(disc(radius), tint)
        for (i, winding) in windings.enumerated() {
            let axis = turn.act(winding.axis)
            // Any two directions across the axis.
            let u = simd_normalize(simd_cross(axis, abs(axis.z) < 0.9 ? SIMD3(0, 0, 1) : SIMD3(1, 0, 0))), v = simd_cross(axis, u)
            let strands = CGMutablePath()
            for offset in winding.offsets {
                let ring = (1 - offset * offset).squareRoot()
                var isDrawing = false
                for step in 0...32 {
                    let angle = Double(step) * .pi / 16
                    let point = (axis * offset + (u * cos(angle) + v * sin(angle)) * ring) * (radius - 1.6)
                    guard point.z > 0 else {
                        isDrawing = false
                        continue
                    }
                    let spot = CGPoint(x: point.x, y: point.y)
                    isDrawing ? strands.addLine(to: spot) : strands.move(to: spot)
                    isDrawing = true
                }
            }
            add(strands.copy(strokingWithWidth: 2.2, lineCap: .round, lineJoin: .round, miterLimit: 1),
                i == 1 ? tint.lightened(by: 0.28) : tint.darkened(by: i == 0 ? 0.2 : 0.3))
        }
        // The ball turns; the light doesn't.
        let down = Tube.lightAngle - atan2(transform.b, transform.a), way = CGPoint(x: cos(down) * radius, y: sin(down) * radius)
        add(crescent(disc(radius), way.x * 0.3, way.y * 0.3), tint.shade)
        add(crescent(disc(radius), -way.x * 0.12, -way.y * 0.12), tint.light)
        return shapes
    }

    static func thread(_ points: [SIMD2<Double>], tint: Tint, transform: CGAffineTransform) -> [PawShape] {
        let spots = points.map { CGPoint(x: $0.x, y: $0.y) }
        let path = CGMutablePath()
        path.move(to: spots[0])
        for (a, b) in zip(spots.dropFirst(), spots.dropFirst(2)) {
            path.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
        }
        path.addLine(to: spots[spots.count - 1])
        return [(CGFloat(4.6), tint.outline), (3, tint.darkened(by: 0.12))].map { width, tint in
            PawShape(path: path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1), tint: tint)
        }.placed(transform)
    }
}
