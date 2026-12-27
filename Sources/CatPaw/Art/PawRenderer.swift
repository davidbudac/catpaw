import AppKit

/// Offline drawing of the same shapes the live layers use.
enum PawRenderer {
    static func draw(_ drawing: Drawing, in context: CGContext, scale: CGFloat = 1) {
        draw(drawing.shapes, in: context, shadow: drawing.lift != nil, lift: drawing.lift ?? 0, scale: scale, opacity: drawing.opacity)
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
            if let picture = shape.picture {
                draw(picture, within: picture.isClipped ? shape.path : nil, in: context)
                continue
            }
            context.addPath(shape.path)
            context.setFillColor(shape.tint.cgColor)
            context.fillPath()
        }
        context.endTransparencyLayer()
        context.restoreGState()
    }

    private static func draw(_ picture: Picture, within path: CGPath?, in context: CGContext) {
        context.saveGState()
        if let path {
            context.addPath(path)
            context.clip()
        }
        context.concatenate(picture.place)
        // Images are drawn from the bottom up.
        context.translateBy(x: picture.frame.minX, y: picture.frame.maxY)
        context.scaleBy(x: 1, y: -1)
        context.interpolationQuality = .high
        context.setAlpha(picture.opacity)
        context.draw(picture.image, in: CGRect(origin: .zero, size: picture.frame.size))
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

    /// A face looking up from the bottom of a tile. Without a design it is drawn, in the given coat.
    static func portrait(_ kind: Design.Kind?, coat: Coat = .ginger, size: CGSize = CGSize(width: 124, height: 84)) -> CGImage {
        image(size: size) { context in
            let transform = CGAffineTransform(translationX: size.width / 2, y: 53).scaledBy(x: 0.56, y: 0.56)
            let head = HeadPose(face: FacePose(open: 1, ears: 1))
            if let portrait = kind?.artist.portrait {
                var canvas = Canvas(transform: transform)
                canvas.add(portrait)
                return draw(canvas.shapes, in: context)
            }
            draw(kind.map { Design(kind: $0).face(for: head, transform: transform) }
                    ?? FaceArtist.shapes(for: head.face, isContent: false, showsTongue: false, hangs: false, coat: coat, costume: nil, transform: transform),
                 in: context)
        }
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
