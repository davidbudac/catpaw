import CoreGraphics

/// Shapes that belong together: they share a shadow and fade as one.
struct Drawing {
    var shapes: [PawShape]
    /// Height above the desktop; `nil` lies flat and casts no shadow.
    var lift: CGFloat?
    var opacity: CGFloat = 1
    /// Only what is inside of this shows.
    var clip: CGPath?
}

/// How the cat looks on this visit.
struct Look {
    var coat: Coat
    var style: PawStyle
    var costume: Costume?
}

extension PerformancePlayer: Visitor {
    func drawings(_ look: Look, in transform: CGAffineTransform) -> [Drawing] {
        prints.map { print in
            Drawing(shapes: PawArtist.print(for: print.pose, shoulder: print.shoulder, coat: look.coat, style: look.style,
                                            transform: transform),
                    lift: nil, opacity: print.opacity * PawArtist.printStrength)
        } + (scratches + paws.compactMap(\.scratch)).map { scratch in
            Drawing(shapes: PawArtist.scratches(scratch, coat: look.coat, style: look.style, transform: transform),
                    lift: nil, opacity: scratch.opacity * PawArtist.scratchStrength)
        } + paws.filter { !$0.isFinished }.map { $0.drawing(look, palmDown: !move.showsBeans, in: transform) }
    }
}

extension PawPlayer {
    /// Whatever it does on the screen, it does with the beans underneath.
    func drawing(_ look: Look, palmDown: Bool = true, curl: Double = 0, in transform: CGAffineTransform) -> Drawing {
        let pose = pose
        return Drawing(shapes: PawArtist.shapes(for: pose, shoulder: shoulder, coat: look.coat, style: look.style, costume: look.costume,
                                                palmDown: palmDown, curl: curl, flex: flex, transform: transform),
                       lift: pose.lift)
    }
}
