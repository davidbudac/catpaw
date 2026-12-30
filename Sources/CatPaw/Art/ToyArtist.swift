import CoreGraphics

enum ToyArtist {
    static func fish(_ transform: CGAffineTransform, flex: ToyFlex? = nil) -> [PawShape] { fish.placed(transform, flex) }
    static let fishtail = ToyFlex.End(4, 0, toward: SIMD2(1, 0), length: 12, give: 0.7)

    private static let fish: [PawShape] = {
        func shape(_ path: CGPath, _ tint: UInt32) -> PawShape { PawShape(path: path, tint: Tint(tint)) }
        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: 12, y: 0))
        tail.addQuadCurve(to: CGPoint(x: 31, y: -14), control: CGPoint(x: 22, y: -12))
        tail.addQuadCurve(to: CGPoint(x: 31, y: 14), control: CGPoint(x: 24, y: 0))
        tail.addQuadCurve(to: CGPoint(x: 12, y: 0), control: CGPoint(x: 22, y: 12))
        let body = CGMutablePath()
        body.move(to: CGPoint(x: -26, y: 1))
        body.addQuadCurve(to: CGPoint(x: 18, y: 0), control: CGPoint(x: -4, y: -27))
        body.addQuadCurve(to: CGPoint(x: -26, y: 1), control: CGPoint(x: -4, y: 27))
        let gill = CGMutablePath()
        gill.move(to: CGPoint(x: -9, y: -7))
        gill.addQuadCurve(to: CGPoint(x: -9, y: 7), control: CGPoint(x: -4, y: 0))
        let scales = CGMutablePath()
        for (x, y) in [(0, -4), (0, 4), (6, 0), (6, -7), (6, 7), (12, -3), (12, 3)] as [(CGFloat, CGFloat)] {
            scales.move(to: CGPoint(x: x, y: y - 2.6))
            scales.addQuadCurve(to: CGPoint(x: x, y: y + 2.6), control: CGPoint(x: x + 3.4, y: y))
        }
        return [
            shape(tail, 0x4E93B5), shape(body, 0x6FB4D2),
            // Scales
            shape(scales.copy(strokingWithWidth: 1.5, lineCap: .round, lineJoin: .round, miterLimit: 1), 0x5AA0C0),
            shape(gill.copy(strokingWithWidth: 2, lineCap: .round, lineJoin: .round, miterLimit: 1), 0x4E93B5),
            shape(CGPath(ellipseIn: CGRect(x: -19, y: -5, width: 5, height: 5), transform: nil), 0x26323B),
            shape(CGPath(ellipseIn: CGRect(x: -18.4, y: -4.4, width: 1.8, height: 1.8), transform: nil), 0xFFFFFF),
        ].finished(outline: 1)
    }()

    static func laser(at point: CGPoint, brightness: Double, _ transform: CGAffineTransform) -> [Drawing] {
        let rings: [(radius: Double, tint: UInt32, opacity: Double)] = [
            (17, 0xFF3B30, 0.16), (10, 0xFF3B30, 0.35), (5.5, 0xFF2D20, 1), (2.2, 0xFFE3DF, 1),
        ]
        return rings.compactMap { radius, tint, opacity in
            var transform = transform
            let circle = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
            return CGPath(ellipseIn: circle, transform: nil).copy(using: &transform).map {
                Drawing(shapes: [PawShape(path: $0, tint: Tint(tint))], lift: nil, opacity: opacity * brightness)
            }
        }
    }
}
