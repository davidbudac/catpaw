import AppKit

/// Draws each gift about 44 units across, centred on the origin, y down.
enum GiftArtist {
    static func shapes(_ gift: Gift, flex: ToyFlex? = nil, transform: CGAffineTransform) -> [PawShape] {
        guard gift == .mouse else { return finished[gift]!.placed(transform, flex) }
        // Its tail is a string: however it lies, it is as thick as before.
        let string = flex.map { bent(tail, by: $0.bent) } ?? tail
        let shapes = [PawShape(path: stroke(3.2) { $0.addPath(string) }, tint: Tint(0xE79AA0))].finished(outline: 1)
        return (shapes + finished[gift]!).placed(transform, flex?.body)
    }

    private static let finished = Dictionary(uniqueKeysWithValues: Gift.allCases.map { ($0, parts($0).finished(outline: 1)) })
    private static let tail: CGPath = {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 12, y: 6))
        path.addCurve(to: CGPoint(x: 27, y: -8), control1: CGPoint(x: 28, y: 14), control2: CGPoint(x: 18, y: -6))
        return path
    }()

    private static func parts(_ gift: Gift) -> [PawShape] {
        var shapes: [PawShape] = []
        func add(_ path: CGPath, _ tint: UInt32) { shapes.append(PawShape(path: path, tint: Tint(tint))) }
        switch gift {
        case .button:
            add(disc(0, 0, 20), 0xC9483F)
            add(disc(0, 0, 17.5), 0xE8685A)
            add(ring(0, 0, 13, 1.8), 0xC9483F)
            for (x, y) in [(-4.6, -4.6), (4.6, -4.6), (-4.6, 4.6), (4.6, 4.6)] as [(CGFloat, CGFloat)] { add(disc(x, y, 2.6), 0x8E2C28) }
            add(stroke(3) { $0.line(-4.6, -4.6, 4.6, 4.6) }, 0xFFF1DC)
            add(stroke(3) { $0.line(4.6, -4.6, -4.6, 4.6) }, 0xFFF1DC)
        case .feather:
            let vane = CGMutablePath()
            vane.move(to: CGPoint(x: -13, y: 14))
            vane.addCurve(to: CGPoint(x: 22, y: -25), control1: CGPoint(x: -22, y: -10), control2: CGPoint(x: 0, y: -26))
            vane.addCurve(to: CGPoint(x: -13, y: 14), control1: CGPoint(x: 25, y: -2), control2: CGPoint(x: 9, y: 17))
            add(vane, 0x5B9BD0)
            // The tip is darker, like a jay's.
            add(vane.intersection(disc(24, -26, 21)), 0x3F6FA6)
            for (x, y) in [(-1, 13), (10, 5)] as [(CGFloat, CGFloat)] {
                let gap = CGMutablePath()
                gap.addLines(between: [CGPoint(x: x + 5, y: y + 6), CGPoint(x: x - 6, y: y - 6), CGPoint(x: x + 9, y: y + 1)])
                gap.closeSubpath()
                add(gap.intersection(vane), 0x3F6FA6)
            }
            add(stroke(2.4) {
                $0.move(to: CGPoint(x: -22, y: 24))
                $0.addQuadCurve(to: CGPoint(x: 16, y: -18), control: CGPoint(x: -8, y: 4))
            }, 0xF4F1EA)
        case .leaf:
            let blade = CGMutablePath()
            blade.move(to: CGPoint(x: 0, y: -25))
            blade.addCurve(to: CGPoint(x: 0, y: 17), control1: CGPoint(x: 26, y: -11), control2: CGPoint(x: 18, y: 13))
            blade.addCurve(to: CGPoint(x: 0, y: -25), control1: CGPoint(x: -18, y: 13), control2: CGPoint(x: -26, y: -11))
            add(blade, 0xE08B35)
            add(blade.intersection(CGPath(rect: CGRect(x: 0, y: -30, width: 40, height: 60), transform: nil)), 0xD0762A)
            add(stroke(2.2) { path in
                path.line(0, -16, 0, 25)
                for y in [-7, 1, 9] as [CGFloat] {
                    path.line(0, y, 9, y - 6)
                    path.line(0, y, -9, y - 6)
                }
            }, 0x9C5420)
        case .shell:
            let fan = CGMutablePath()
            fan.move(to: CGPoint(x: -6, y: 18))
            let rim = (0...6).map { i -> CGPoint in
                let angle = -CGFloat.pi * (0.06 + 0.88 * CGFloat(i) / 6)
                return CGPoint(x: -cos(angle) * 23, y: 3 + sin(angle) * 23)
            }
            fan.addLine(to: rim[0])
            for (a, b) in zip(rim, rim.dropFirst()) {
                let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                fan.addQuadCurve(to: b, control: CGPoint(x: mid.x * 1.32, y: 3 + (mid.y - 3) * 1.32))
            }
            fan.addLine(to: CGPoint(x: 6, y: 18))
            fan.closeSubpath()
            add(CGPath(roundedRect: CGRect(x: -11, y: 12, width: 22, height: 9), cornerWidth: 4, cornerHeight: 4, transform: nil), 0xE79A90)
            add(fan, 0xF9BFB2)
            add(stroke(2) { path in for point in rim.dropFirst().dropLast() { path.line(0, 17, point.x * 0.93, 3 + (point.y - 3) * 0.93) } }, 0xE79A90)
        case .acorn:
            let nut = CGMutablePath()
            nut.move(to: CGPoint(x: -14, y: -5))
            nut.addCurve(to: CGPoint(x: 0, y: 23), control1: CGPoint(x: -15, y: 10), control2: CGPoint(x: -5, y: 17))
            nut.addCurve(to: CGPoint(x: 14, y: -5), control1: CGPoint(x: 5, y: 17), control2: CGPoint(x: 15, y: 10))
            nut.closeSubpath()
            add(nut, 0xC98A4B)
            add(CGPath(ellipseIn: CGRect(x: -9, y: -3, width: 5, height: 13), transform: nil), 0xE0AB72)
            add(stroke(4.5) { $0.line(0, -16, 3, -24) }, 0x6B4A30)
            let cap = CGMutablePath()
            cap.move(to: CGPoint(x: -18, y: -4))
            cap.addCurve(to: CGPoint(x: 18, y: -4), control1: CGPoint(x: -16, y: -24), control2: CGPoint(x: 16, y: -24))
            cap.addQuadCurve(to: CGPoint(x: -18, y: -4), control: CGPoint(x: 0, y: 3))
            add(cap, 0x8A6242)
            for (x, y) in [(-9, -8), (0, -7), (9, -8), (-4.5, -13), (4.5, -13)] as [(CGFloat, CGFloat)] { add(disc(x, y, 1.7), 0x6B4A30) }
        case .bottleCap:
            let teeth = 18
            let crown = CGMutablePath()
            for i in 0..<teeth * 2 {
                let angle = CGFloat(i) * .pi / CGFloat(teeth), r: CGFloat = i.isMultiple(of: 2) ? 21.5 : 18.5
                let point = CGPoint(x: cos(angle) * r, y: sin(angle) * r)
                i == 0 ? crown.move(to: point) : crown.addLine(to: point)
            }
            crown.closeSubpath()
            add(crown, 0x2F7D6B)
            add(disc(0, 0, 15.5), 0x3E9C86)
            let star = CGMutablePath()
            for i in 0..<10 {
                let angle = CGFloat(i) * .pi / 5 - .pi / 2, r: CGFloat = i.isMultiple(of: 2) ? 11.5 : 5
                let point = CGPoint(x: cos(angle) * r, y: sin(angle) * r)
                i == 0 ? star.move(to: point) : star.addLine(to: point)
            }
            star.closeSubpath()
            add(star, 0xFFF1DC)
        case .key:
            add(ring(-13, 0, 8, 5.2), 0xC99A3B)
            add(stroke(5) { $0.line(-4, 0, 23, 0) }, 0xC99A3B)
            add(stroke(4.4) { $0.line(20, 0, 20, 9) }, 0xC99A3B)
            add(stroke(4.4) { $0.line(12, 0, 12, 7) }, 0xC99A3B)
            add(ring(-13, 0, 8.6, 1.4), 0xE9C46A)
            add(stroke(1.4) { $0.line(-2, -1, 21, -1) }, 0xE9C46A)
        case .mouse:
            let body = CGMutablePath()
            body.move(to: CGPoint(x: -23, y: 7))
            body.addCurve(to: CGPoint(x: 16, y: 1), control1: CGPoint(x: -14, y: -16), control2: CGPoint(x: 13, y: -19))
            body.addCurve(to: CGPoint(x: -23, y: 7), control1: CGPoint(x: 18, y: 17), control2: CGPoint(x: -12, y: 15))
            add(body, 0x9AA3AD)
            add(disc(-7, -9, 7), 0x7F8893)
            add(disc(-7, -9, 4.2), 0xE79AA0)
            add(disc(-14, 0.5, 1.9), 0x26222B)
            add(disc(-22.5, 6.5, 2.8), 0xE79AA0)
            // Where it was stitched together.
            add(stroke(1.6) { path in for x in [1, 6, 11] as [CGFloat] { path.line(x, -5, x + 1.5, 0) } }, 0x6C747E)
        }
        return shapes
    }

    /// For the diary.
    static func icon(_ gift: Gift) -> NSImage {
        let size = CGSize(width: 18, height: 18)
        let image = PawRenderer.image(size: size, pixelScale: 3) { context in
            PawRenderer.draw(shapes(gift, transform: CGAffineTransform(translationX: 9, y: 9).scaledBy(x: 0.34, y: 0.34)), in: context, shadow: false)
        }
        return NSImage(cgImage: image, size: size)
    }

    private static func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil)
    }

    private static func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ width: CGFloat) -> CGPath {
        disc(x, y, r).copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1)
    }

    private static func stroke(_ width: CGFloat, _ draw: (CGMutablePath) -> Void) -> CGPath {
        let path = CGMutablePath()
        draw(path)
        return path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1)
    }
}

private extension CGMutablePath {
    func line(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) {
        move(to: CGPoint(x: x0, y: y0))
        addLine(to: CGPoint(x: x1, y: y1))
    }
}
