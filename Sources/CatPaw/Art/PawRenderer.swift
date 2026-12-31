import AppKit

/// Offline drawing of the same shapes the live layers use.
enum PawRenderer {
    static func draw(_ drawing: Drawing, in context: CGContext, scale: CGFloat = 1) {
        context.saveGState()
        if let clip = drawing.clip {
            context.addPath(clip)
            context.clip()
        }
        draw(drawing.shapes, in: context, shadow: drawing.lift != nil, lift: drawing.lift ?? 0, scale: scale, opacity: drawing.opacity)
        context.restoreGState()
    }

    static func draw(_ shapes: [PawShape], in context: CGContext, shadow: Bool = true, lift: CGFloat = 0,
                     scale: CGFloat = 1, opacity: CGFloat = 1) {
        context.saveGState()
        context.setAlpha(opacity)
        if shadow {
            // Shadow offsets ignore the current transform: y is up here.
            context.setShadow(offset: CGSize(width: 0, height: -(2 + 7 * lift) * scale), blur: (5 + 9 * lift) * scale * 2,
                              color: CGColor(gray: 0, alpha: 0.26))
        }
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        for shape in shapes {
            context.addPath(shape.path)
            context.setFillColor(shape.tint.cgColor)
            context.fillPath()
        }
        context.endTransparencyLayer()
        context.restoreGState()
    }

    /// A bitmap with a y-down coordinate system, like the live stage.
    static func image(size: CGSize, pixelScale: CGFloat = 2, _ draw: (CGContext) -> Void) -> CGImage {
        let context = CGContext(data: nil, width: Int(size.width * pixelScale), height: Int(size.height * pixelScale),
                                bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.translateBy(x: 0, y: size.height * pixelScale)
        context.scaleBy(x: pixelScale, y: -pixelScale)
        draw(context)
        return context.makeImage()!
    }

    /// The paw from the app icon, with its heart and beans cut out. Only a
    /// silhouette: the menu bar gives it its colour.
    static func menuBarIcon() -> NSImage {
        let size = CGSize(width: 18, height: 18)
        let cutout = image(size: size) { context in
            let pose = Pose(x: 3, y: 50, wrist: 0.1, splay: 0.7)
            let transform = CGAffineTransform(translationX: 8.7, y: 0).scaledBy(x: 0.175, y: 0.175)
            draw(PawArtist.shapes(for: pose, coat: .ginger, style: .mochi, transform: transform), in: context, shadow: false)
            context.setBlendMode(.clear)
            // A little larger than they are, or they would close up at this size.
            context.setLineWidth(0.6)
            for bean in PawArtist.print(for: pose, coat: .ginger, style: .mochi, transform: transform) {
                context.addPath(bean.path)
                context.drawPath(using: .fillStroke)
            }
        }
        let icon = NSImage(cgImage: cutout, size: size)
        icon.isTemplate = true
        icon.accessibilityDescription = "CatPaw"
        return icon
    }

    /// A paw waving from the top of a small tile, for the coat picker.
    static func thumbnail(_ coat: Coat, style: PawStyle, size: CGSize = CGSize(width: 64, height: 72)) -> CGImage {
        image(size: size) { context in
            let pose = Pose(x: 3, y: 86, wrist: 0.12, splay: 0.45)
            let transform = CGAffineTransform(translationX: size.width / 2 - 1, y: -7).scaledBy(x: 0.54, y: 0.54)
            draw(PawArtist.shapes(for: pose, coat: coat, style: style, transform: transform), in: context)
        }
    }
}
