import CoreGraphics

/// What the stage needs to know about a display. Frames use AppKit's global,
/// y-up coordinates.
struct Display: Equatable {
    var frame: CGRect
    /// The camera housing, if this display has one.
    var notch: CGRect?
}

enum Edge: CaseIterable {
    case top, bottom, left, right

    /// Rotates the perch's local frame (+y into the screen) into y-down space.
    var angle: CGFloat {
        switch self {
        case .top: 0
        case .bottom: .pi
        case .left: -.pi / 2
        case .right: .pi / 2
        }
    }
}

/// Where the cat likes to hide.
enum HidingSpot: String, CaseIterable, Identifiable {
    case automatic, top, anyEdge

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: "Notch, or nearest edge"
        case .top: "Notch, or top edge"
        case .anyEdge: "Always nearest edge"
        }
    }
}

/// A point on a screen edge (or the bottom of the notch) that a paw reaches
/// out from. Something opaque is always behind it: the bezel or the notch.
struct Perch: Equatable {
    var edge: Edge
    /// Global, y-up.
    var origin: CGPoint
    var display: CGRect
    /// The hiding place, if it is the notch.
    var notch: CGRect?

    /// Picks a hiding place for a reaction at `cursor`.
    static func choose(for cursor: CGPoint, displays: [Display], spot: HidingSpot, scale: CGFloat,
                       using rng: inout some RandomNumberGenerator) -> Perch? {
        guard let display = nearest(to: cursor, of: displays) else { return nil }
        let frame = display.frame
        var home: Perch?

        if let notch = display.notch, spot != .anyEdge {
            // Keep the paw under the notch, not beside it.
            let room = max(notch.width / 2 - 46 * scale, 0)
            let x = min(max(cursor.x, notch.midX - room), notch.midX + room)
            let perch = Perch(edge: .top, origin: CGPoint(x: x, y: notch.minY), display: frame, notch: notch)
            if spot == .top || perch.reaches(cursor, scale: scale) { return perch }
            home = perch
        }

        let edge: Edge
        if spot == .top {
            edge = .top
        } else {
            // An edge shared with another display has no bezel to hide behind.
            let open = Edge.allCases.filter { edge in
                let outside = frame.pointBeyond(edge, near: cursor)
                return !displays.contains { $0.frame.contains(outside) }
            }
            edge = open.min { frame.distance(to: $0, from: cursor) < frame.distance(to: $1, from: cursor) }
                ?? .top
        }

        // Come in at an angle rather than straight at the cursor.
        let lean = CGFloat.random(in: 30...90, using: &rng) * (Bool.random(using: &rng) ? 1 : -1) * scale
        let perch = Perch(on: edge, of: frame, along: (edge.isHorizontal ? cursor.x : cursor.y) + lean, scale: scale)
        // Too far from everywhere: then it may as well stay at home.
        return perch.reaches(cursor, scale: scale) ? perch : home ?? perch
    }

    /// Picks a hiding place for something the cat does on its own: the same
    /// edges as for a reaction, but anywhere along them.
    static func idle(near cursor: CGPoint, displays: [Display], spot: HidingSpot, scale: CGFloat,
                     using rng: inout some RandomNumberGenerator) -> Perch? {
        guard let display = nearest(to: cursor, of: displays) else { return nil }
        let frame = display.frame
        if let notch = display.notch, spot != .anyEdge {
            return Perch(edge: .top, origin: CGPoint(x: notch.midX, y: notch.minY), display: frame, notch: notch)
        }
        let fraction = CGFloat.random(in: 0.2...0.8, using: &rng)
        func perch(on edge: Edge) -> Perch {
            let along = edge.isHorizontal ? frame.minX + frame.width * fraction : frame.minY + frame.height * fraction
            return Perch(on: edge, of: frame, along: along, scale: scale)
        }
        guard spot != .top else { return perch(on: .top) }
        let open = Edge.allCases.map(perch).filter { perch in
            let outside = frame.pointBeyond(perch.edge, near: perch.origin)
            return !displays.contains { $0.frame.contains(outside) }
        }
        return open.min { frame.distance(to: $0.edge, from: cursor) < frame.distance(to: $1.edge, from: cursor) }
            ?? perch(on: .top)
    }

    /// On this edge and no other, as near to `cursor` as it gets.
    static func on(_ edge: Edge, near cursor: CGPoint, displays: [Display], scale: CGFloat) -> Perch? {
        nearest(to: cursor, of: displays).map {
            Perch(on: edge, of: $0.frame, along: edge.isHorizontal ? cursor.x : cursor.y, scale: scale)
        }
    }

    private static func nearest(to cursor: CGPoint, of displays: [Display]) -> Display? {
        displays.first { $0.frame.contains(cursor) }
            ?? displays.min { $0.frame.distance(to: cursor) < $1.frame.distance(to: cursor) }
    }

    init(edge: Edge, origin: CGPoint, display: CGRect, notch: CGRect? = nil) {
        self.notch = notch
        self.edge = edge
        self.origin = origin
        self.display = display
    }

    private init(on edge: Edge, of frame: CGRect, along: CGFloat, scale: CGFloat) {
        let margin = 80 * scale
        let x = min(max(along, frame.minX + margin), frame.maxX - margin)
        let y = min(max(along, frame.minY + margin), frame.maxY - margin)
        let origin = switch edge {
        case .top: CGPoint(x: x, y: frame.maxY)
        case .bottom: CGPoint(x: x, y: frame.minY)
        case .left: CGPoint(x: frame.minX, y: y)
        case .right: CGPoint(x: frame.maxX, y: y)
        }
        self.init(edge: edge, origin: origin, display: frame)
    }

    /// The same place, moved just enough to fit something wide, and the
    /// largest scale at which that is hidden completely.
    func fitting(halfWidth: CGFloat, scale: CGFloat) -> (perch: Perch, scale: CGFloat) {
        if let notch {
            var perch = self
            perch.origin.x = notch.midX
            return (perch, min(scale, notch.width / 2 / halfWidth))
        }
        let along = edge.isHorizontal ? origin.x : origin.y
        // `init` keeps 80 units clear of the corners.
        return (Perch(on: edge, of: display, along: along, scale: scale * (halfWidth + 24) / 80), scale)
    }

    /// Converts a global point into the local frame, in points.
    func local(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - origin.x, y: origin.y - point.y)
            .applying(CGAffineTransform(rotationAngle: -edge.angle))
    }

    /// And back again.
    func global(_ local: CGPoint) -> CGPoint {
        let turned = local.applying(CGAffineTransform(rotationAngle: edge.angle))
        return CGPoint(x: origin.x + turned.x, y: origin.y - turned.y)
    }

    func reaches(_ point: CGPoint, scale: CGFloat) -> Bool {
        let local = local(point)
        return Reach.covers(CGPoint(x: local.x / scale, y: local.y / scale))
    }

    /// The visible part of the display in the local frame, in paw units.
    func room(scale: CGFloat) -> CGRect {
        let a = local(CGPoint(x: display.minX, y: display.minY)), b = local(CGPoint(x: display.maxX, y: display.maxY))
        let all = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
        // Beside the notch there is a little more screen, but no stage.
        return all.intersection(CGRect(x: all.minX, y: 0, width: all.width, height: all.height))
            .applying(CGAffineTransform(scaleX: 1 / scale, y: 1 / scale))
    }

    /// Converts local paw units into the y-down coordinates of a window at `frame`.
    func transform(into frame: CGRect, scale: CGFloat) -> CGAffineTransform {
        CGAffineTransform(translationX: origin.x - frame.minX, y: frame.maxY - origin.y)
            .rotated(by: edge.angle)
            .scaledBy(x: scale, y: scale)
    }

    /// The smallest window that fits everything a paw could do from here.
    /// It ends at the perch, so the arm is cut off cleanly at the screen edge
    /// or the bottom of the notch and can never show beside the notch.
    func stageFrame(scale: CGFloat, wholeScreen: Bool = false) -> CGRect {
        let depth = wholeScreen ? display.width + display.height : (Reach.maximum + 130) * scale
        let half = wholeScreen ? display.width + display.height : (Reach.maximum * sin(Reach.maximumAngle) + 140) * scale
        let rect = switch edge {
        case .top: CGRect(x: origin.x - half, y: origin.y - depth, width: half * 2, height: depth)
        case .bottom: CGRect(x: origin.x - half, y: origin.y, width: half * 2, height: depth)
        case .left: CGRect(x: origin.x, y: origin.y - half, width: depth, height: half * 2)
        case .right: CGRect(x: origin.x - depth, y: origin.y - half, width: depth, height: half * 2)
        }
        return rect.intersection(display).integral
    }
}

extension Edge {
    var isHorizontal: Bool { self == .top || self == .bottom }
}

private extension CGRect {
    func distance(to point: CGPoint) -> CGFloat {
        hypot(max(minX - point.x, 0, point.x - maxX), max(minY - point.y, 0, point.y - maxY))
    }

    func distance(to edge: Edge, from point: CGPoint) -> CGFloat {
        switch edge {
        case .top: maxY - point.y
        case .bottom: point.y - minY
        case .left: point.x - minX
        case .right: maxX - point.x
        }
    }

    func pointBeyond(_ edge: Edge, near point: CGPoint) -> CGPoint {
        switch edge {
        case .top: CGPoint(x: point.x, y: maxY + 2)
        case .bottom: CGPoint(x: point.x, y: minY - 2)
        case .left: CGPoint(x: minX - 2, y: point.y)
        case .right: CGPoint(x: maxX + 2, y: point.y)
        }
    }
}

/// Where the cat sleeps when all of it is out: on the bottom edge of the screen, in one of its corners.
enum Corner: String, CaseIterable, Identifiable {
    case left, right

    var id: String { rawValue }
    var title: String { self == .left ? "Bottom left" : "Bottom right" }

    /// How far a sleeper reaches to either side, letters and cushion included, and how high it jumps with a hat on.
    static let reach = (left: 176.0, right: 192.0, top: 420.0)

    /// The window for it, and where its floor is in there, with y down. A Dock at the side is in the way;
    /// one along the bottom usually leaves the corners free.
    func place(on screen: CGRect, besides visible: CGRect, scale: CGFloat, floor: CGFloat, onCushion: Bool) -> (frame: CGRect, origin: CGPoint) {
        let gap: CGFloat = 8, half: (left: CGFloat, right: CGFloat) = (164, onCushion ? 180 : 160)
        let x = self == .left ? visible.minX + gap + half.left * scale : visible.maxX - gap - half.right * scale
        let frame = CGRect(x: x - Self.reach.left * scale, y: screen.minY, width: (Self.reach.left + Self.reach.right) * scale, height: Self.reach.top * scale)
            .intersection(screen)
        return (frame, CGPoint(x: x - frame.minX, y: frame.height - floor * scale))
    }
}
