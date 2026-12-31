import Shim

/// The app's `Nook` for a web page: a corner of a box, and who sleeps there. Points come in with y down.
final class WebNook {
    private var cat: Napper?
    private var isStill = false
    private var origin = CGPoint.zero
    private var bed = (corner: Corner.right, scale: 0.6, hasCushion: true)
    private var naps: [Nap] = []
    private var rng = SeededGenerator(seed: 1)
    var screen = CGSize(width: 1000, height: 600) { didSet { settle() } }
    var look = Look(coat: .ginger, style: .chubby, costume: nil)

    var isOccupied: Bool { cat != nil }

    /// `nil` lets the cat choose.
    func lie(_ nap: Nap?, isShort: Bool, isCalm: Bool, corner: Corner, scale: Double, hasCushion: Bool, seed: UInt64) {
        rng = SeededGenerator(seed: seed)
        let nap = nap ?? .next(after: naps, using: &rng)
        naps = naps.suffix(2) + [nap]
        bed = (corner, scale, hasCushion)
        settle()
        var cat = Napper(nap, isShort: isShort, seed: seed)
        if isCalm { cat.keepStill() }
        (self.cat, isStill) = (cat, isCalm)
    }

    private func settle() {
        let room = CGRect(x: 0, y: 0, width: screen.width, height: screen.height)
        let place = bed.corner.place(on: room, besides: room, scale: bed.scale, floor: NapArtist.floor(onCushion: bed.hasCushion), onCushion: bed.hasCushion)
        origin = CGPoint(x: place.frame.minX + place.origin.x, y: screen.height - place.frame.height + place.origin.y)
    }

    /// Returns whether next to nothing moves, and what happened.
    func tick(_ dt: Double, cursor: CGPoint) -> (isResting: Bool, happenings: [Happening]) {
        let mouse = local(cursor)
        cat?.advance(dt, cursor: mouse)
        guard let cat, !cat.hasLeft else {
            clear()
            return (false, [])
        }
        let happenings = self.cat?.collectHappenings() ?? []
        return (cat.isResting && !cat.covers(mouse), happenings)
    }

    func poke(at point: CGPoint) { cat?.poke(at: local(point)) }
    func catches(_ point: CGPoint) -> Bool { cat?.catchesClick(at: local(point)) ?? false }
    func leave(quickly isQuick: Bool) { isStill ? clear() : cat?.leave(quickly: isQuick) }
    func clear() { cat = nil }

    func drawings() -> [Drawing] {
        guard let cat else { return [] }
        return NapArtist.drawings(of: cat, look, onCushion: bed.hasCushion, in: CGAffineTransform(translationX: origin.x, y: origin.y).scaledBy(x: bed.scale, y: bed.scale))
    }

    private func local(_ point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - origin.x) / bed.scale, y: (point.y - origin.y) / bed.scale + (bed.hasCushion ? NapArtist.cushionHeight - 4 : 0))
    }
}
