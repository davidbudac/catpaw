import CoreGraphics

/// Shapes that belong together: they share a shadow and fade as one.
struct Drawing {
    var shapes: [PawShape]
    /// Height above the desktop; `nil` lies flat and casts no shadow.
    var lift: CGFloat?
    var opacity: CGFloat = 1
}

/// How the cat looks on this visit.
struct Look {
    var coat: Coat
    var style: PawStyle
    var costume: Costume?
    /// Drawn in an entirely different manner; the coat and the paw don't apply.
    var design: Design?
}

extension PerformancePlayer: Visitor {
    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        prints.map { print in
            Drawing(shapes: look.design?.print(for: print.pose, shoulder: print.shoulder, transform: transform)
                        ?? PawArtist.print(for: print.pose, shoulder: print.shoulder, coat: look.coat, style: look.style,
                                            transform: transform),
                    lift: nil, opacity: print.opacity * PawArtist.printStrength)
        } + paws.filter { !$0.isFinished }.map { $0.drawing(look, in: transform) }
    }
}

extension PawPlayer {
    func drawing(_ look: Look, palmDown: Bool = false, in transform: CGAffineTransform) -> Drawing {
        let pose = pose
        return Drawing(shapes: look.design?.paw(for: pose, shoulder: shoulder, costume: look.costume, palmDown: palmDown, transform: transform)
                           ?? PawArtist.shapes(for: pose, shoulder: shoulder, coat: look.coat, style: look.style, costume: look.costume,
                                                palmDown: palmDown, transform: transform),
                       lift: pose.lift)
    }
}
