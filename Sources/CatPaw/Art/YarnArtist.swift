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

    static func ball(at center: CGPoint, radius: Double, turn: simd_quatd, tint: Tint, transform: CGAffineTransform) -> [PawShape] {
        var place = CGAffineTransform(translationX: center.x, y: center.y).concatenating(transform)
        var shapes: [PawShape] = []
        func add(_ path: CGPath, _ tint: Tint) {
            if let path = path.copy(using: &place) { shapes.append(PawShape(path: path, tint: tint)) }
        }
        add(CGPath(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2), transform: nil), tint)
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
        return shapes
    }

    static func line(through points: [SIMD2<Double>]) -> CGPath {
        let spots = points.map { CGPoint(x: $0.x, y: $0.y) }
        let path = CGMutablePath()
        path.move(to: spots[0])
        for (a, b) in zip(spots.dropFirst(), spots.dropFirst(2)) {
            path.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
        }
        path.addLine(to: spots[spots.count - 1])
        return path
    }

    static func thread(_ points: [SIMD2<Double>], tint: Tint, transform: CGAffineTransform) -> [PawShape] {
        var transform = transform
        return [line(through: points).copy(strokingWithWidth: 3, lineCap: .round, lineJoin: .round, miterLimit: 1).copy(using: &transform)]
            .compactMap { $0.map { PawShape(path: $0, tint: tint.darkened(by: 0.12)) } }
    }
}
