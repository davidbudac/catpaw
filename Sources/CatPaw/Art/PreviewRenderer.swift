import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Developer previews: `CatPaw render <folder>` draws the art and every move
/// without opening a window, so motion can be reviewed as still images.
enum PreviewRenderer {
    static func render(to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try write(coatSheet(), to: folder.appending(path: "coats.png"))
        try write(faceSheet(), to: folder.appending(path: "faces.png"))
        for move in Move.allCases {
            try write(filmstrip(Scene(.move(move))), to: folder.appending(path: "move-\(move.rawValue).png"))
        }
        try write(tigerSheet(), to: folder.appending(path: "tiger.png"))
        try write(giftSheet(), to: folder.appending(path: "gifts.png"))
        try write(gripSheet(), to: folder.appending(path: "grip.png"))
        try write(washSheet(), to: folder.appending(path: "wash-edges.png"))
        try write(tuckSheet(), to: folder.appending(path: "tuck.png"))
        for nap in Nap.allCases { try write(napSheet(nap), to: folder.appending(path: "nap-\(nap).png")) }
        try write(wholeScreen(), to: folder.appending(path: "to-scale.png"))
        try write(wardrobe(), to: folder.appending(path: "wardrobe.png"))
        for (name, scene) in touches + whims { try write(filmstrip(scene), to: folder.appending(path: "touch-\(name).png")) }
        try writeDemo(to: folder.appending(path: "demo.gif"))
    }

    // MARK: Stills

    private static func coatSheet() -> CGImage {
        let poses = [
            Pose(y: 44, splay: -0.4),
            Pose(x: 20, y: 105, wrist: 0.42, bow: 0.3, splay: 0.9, lift: 0.8),
            Pose(x: -70, y: 170, wrist: -0.12, bow: 0.5, splay: 0.4, lift: 1),
            Pose(x: 80, y: 170, wrist: 0.2, bow: -0.5, splay: -0.6, squash: 0.86),
        ]
        let cell = CGSize(width: 230, height: 250)
        let coats = Coat.allCases
        let size = CGSize(width: cell.width * CGFloat(poses.count) * 2, height: cell.height * CGFloat((coats.count + 1) / 2))
        return PawRenderer.image(size: size, pixelScale: 1) { context in
            for (i, coat) in coats.enumerated() {
                let left = CGFloat(i % 2) * cell.width * CGFloat(poses.count), top = CGFloat(i / 2) * cell.height
                let row = CGRect(x: left, y: top, width: cell.width * CGFloat(poses.count), height: cell.height)
                context.setFillColor(CGColor(gray: (i / 2 + i % 2).isMultiple(of: 2) ? 0.97 : 0.86, alpha: 1))
                context.fill(row)
                for (j, (pose, style)) in zip(poses, PawStyle.allCases).enumerated() {
                    context.saveGState()
                    context.clip(to: row)
                    let transform = CGAffineTransform(translationX: left + (CGFloat(j) + 0.5) * cell.width, y: top)
                    PawRenderer.draw(PawArtist.shapes(for: pose, coat: coat, style: style, transform: transform), in: context,
                                     lift: pose.lift)
                    context.restoreGState()
                }
            }
        }
    }

    /// A move with someone pretending to use the mouse.
    private struct Scene {
        var act: Act
        /// Where the hand is, if it does something other than sit there.
        var hand: ((Double) -> CGPoint)?
        var clicks: [Double] = []
        var release: Double?
        var costume: Costume?
        /// How the move turns out, if not as written.
        var whim: ((Performance) -> Performance)?

        init(_ act: Act, hand: ((Double) -> CGPoint)? = nil, clicks: [Double] = [], release: Double? = nil, costume: Costume? = nil) {
            self.costume = costume
            self.act = act
            self.hand = hand
            self.clicks = clicks
            self.release = release
        }

        func cursor(at time: Double) -> CGPoint {
            if let hand { return hand(time) }
            guard case let .move(move) = act else { return PreviewRenderer.cursor(for: act == .laser ? .chase : .boop, at: time) }
            return PreviewRenderer.cursor(for: move, at: time)
        }

        var showsCursor: Bool {
            guard case let .move(move) = act else { return act != .laser }
            return move.isAtCursor || hand != nil
        }

        func advance(_ player: inout any Visitor, _ dt: Double) {
            let before = player.time
            // Something that has hold of the cursor takes it along.
            player.advance(dt, cursor: player.hold ?? cursor(at: before))
            if let release, release >= before, release < player.time { player.release() }
            for click in clicks where click >= before && click < player.time { player.poke(at: cursor(at: click)) }
        }
    }

    /// Where the previews' thief is once it has started to pull.
    private static let theftSpot: CGPoint = {
        var thief = player(.theft(.shell))
        while thief.time < 4 { thief.advance(1.0 / 240, cursor: CGPoint(x: 0, y: 600)) }
        return (thief as? TheftPlayer)?.spot ?? .zero
    }()

    private static let whims: [(String, Scene)] = {
        func scene(_ move: Move, _ whim: @escaping (Performance) -> Performance) -> Scene {
            var scene = Scene(.move(move))
            scene.whim = whim
            return scene
        }
        return [
            ("distracted", scene(.bap) {
                var rng = SeededGenerator(seed: 2)
                return Choreography.distracted($0, using: &rng)
            }),
            ("encore", scene(.boop, Choreography.encore)),
        ]
    }()

    private static let touches: [(String, Scene)] = {
        // Rubs until three seconds in, then lets go.
        func rub(_ x: Double, _ y: Double) -> (Double) -> CGPoint {
            { $0 < 3 ? CGPoint(x: x + 24 * sin($0 * 13), y: y + 8 * cos($0 * 13)) : CGPoint(x: 130, y: 250) }
        }
        return [
            ("pet-wave", Scene(.move(.wave), hand: rub(8, 84))),
            ("pet-biscuits", Scene(.move(.knead), hand: rub(46, 76))),
            ("high-five", Scene(.move(.wave), hand: { _ in CGPoint(x: 10, y: 96) }, clicks: [1])),
            ("swat", Scene(.move(.wave), hand: { _ in CGPoint(x: 10, y: 96) }, clicks: [0.9, 1.6, 1.9])),
            ("tail", Scene(.tail, hand: { _ in CGPoint(x: 140, y: 280) })),
            ("tail-pull", Scene(.tail, hand: { CGPoint(x: 4 + max($0 - 1.8, 0) * 90, y: 50 + max($0 - 1.8, 0) * 140) },
                                clicks: [1.8], release: 2.9)),
            ("chasetail", Scene(.chaseTail, hand: { _ in CGPoint(x: 140, y: 280) })),
            ("chasetail-pull", Scene(.chaseTail, hand: { CGPoint(x: -18 + max($0 - 2.6, 0) * 60, y: 50 + max($0 - 2.6, 0) * 140) },
                                     clicks: [2.6], release: 3.6)),
            ("grabby", Scene(.move(.grabby), hand: { _ in CGPoint(x: 70, y: 230) })),
            ("grabby-far", Scene(.move(.grabby), hand: { _ in CGPoint(x: -700, y: 420) })),
            ("treat", Scene(.treat)),
            ("laser", Scene(.laser)),
            ("yarn", Scene(.yarn, hand: { _ in CGPoint(x: 130, y: 290) })),
            ("yarn-throw", Scene(.yarn, hand: { CGPoint(x: 70 - min(max($0 - 1.6, 0), 0.3) * 500, y: 200 + min(max($0 - 1.6, 0), 0.3) * 200) },
                                 clicks: [1.2], release: 1.85)),
            ("gift", Scene(.gift(.mouse), hand: { _ in CGPoint(x: 90, y: 260) })),
            ("gift-kept", Scene(.gift(.feather), hand: { _ in CGPoint(x: 6, y: 164) }, clicks: [2.6])),
            ("steal", Scene(.theft(.key), hand: { _ in CGPoint(x: 120, y: 270) })),
            // Comes over for a look, and goes away again.
            ("steal-frozen", Scene(.theft(.key), hand: { CGPoint(x: (2.4...3.6).contains($0) ? 110 : 140, y: (2.4...3.6).contains($0) ? 120 : 300) })),
            ("snatch", Scene(.snatch, hand: { CGPoint(x: 20, y: max(300 - $0 * 160, 150)) })),
            ("steal-foiled", Scene(.theft(.shell), hand: { $0 < 4 ? CGPoint(x: 0, y: 600) : theftSpot }, clicks: [4.2])),
            ("yawn", Scene(.face(.sleepy))),
            ("sneeze", Scene(.face(.sneezy))),
            ("poof", Scene(.face(.poofy))),
            ("hunt", Scene(.hunt)),
            ("wash", Scene(.wash)),
            ("santa", Scene(.move(.chase), costume: .santa)),
            ("nose-boop", Scene(.face(.curious), hand: { _ in CGPoint(x: 6, y: 108) }, clicks: [2.6])),
        ]
    }()

    /// Every mood of the face, from every edge; the last column is a narrow notch.
    private static func faceSheet() -> CGImage {
        let cell = CGSize(width: 260, height: 220)
        let edges: [Edge] = [.top, .bottom, .left, .right]
        // Mood, when to look, and whether it is being petted.
        let moments: [(FaceMood, Double, Bool)] = [(.curious, 0.7, false), (.curious, 2.6, false), (.curious, 2.6, true),
                                                   (.happy, 0.8, false), (.happy, 2.4, false), (.grumpy, 1.9, false),
                                                   (.sleepy, 1.4, false), (.sleepy, 3.1, false)]
        return PawRenderer.image(size: CGSize(width: cell.width * CGFloat(moments.count), height: cell.height * 5), pixelScale: 1) { context in
            for row in 0..<5 {
                for (column, (mood, time, isPetted)) in moments.enumerated() {
                    let edge = edges[row % 4]
                    let tile = CGRect(x: CGFloat(column) * cell.width, y: CGFloat(row) * cell.height, width: cell.width, height: cell.height)
                    let origin = switch edge {
                    case .top: CGPoint(x: tile.midX, y: tile.minY + (row == 4 ? 30 : 0))
                    case .bottom: CGPoint(x: tile.midX, y: tile.maxY)
                    case .left: CGPoint(x: tile.minX, y: tile.midY)
                    case .right: CGPoint(x: tile.maxX, y: tile.midY)
                    }
                    var rng = SeededGenerator(seed: 4)
                    var player = FacePlayer(mood, edge: edge, temperament: .feline, using: &rng)
                    while player.time < time {
                        let rub = CGPoint(x: 20 * sin(player.time * 14), y: 40)
                        player.advance(1.0 / 60, cursor: isPetted ? rub : CGPoint(x: 150, y: 190))
                    }
                    context.saveGState()
                    context.clip(to: tile)
                    context.setFillColor(CGColor(gray: (row + column).isMultiple(of: 2) ? 0.95 : 0.86, alpha: 1))
                    context.fill(tile)
                    if row == 4 {
                        context.setFillColor(CGColor(gray: 0, alpha: 1))
                        context.fill(CGRect(x: tile.midX - 81, y: tile.minY, width: 162, height: 30))
                        context.clip(to: CGRect(x: tile.minX, y: tile.minY + 30, width: tile.width, height: tile.height - 30))
                    }
                    let transform = CGAffineTransform(translationX: origin.x, y: origin.y).rotated(by: edge.angle)
                    let coat = Coat.allCases[(row * moments.count + column) % Coat.allCases.count]
                    for drawing in player.drawings(Look(coat: coat, style: .jelly, costume: row == 4 ? .santa : nil), in: transform) {
                        PawRenderer.draw(drawing, in: context)
                    }
                    context.restoreGState()
                }
            }
        }
    }

    /// The tiger from every edge, next to the cat at the same scale.
    private static func tigerSheet() -> CGImage {
        let cell = CGSize(width: 440, height: 400)
        let moments: [(Act, Double, Coat)] = [(.face(.curious), 2.6, .ginger), (.face(.roaring), 1, .tiger), (.face(.roaring), 2, .tiger),
                                              (.face(.roaring), 2.95, .tiger), (.face(.roaring), 4.6, .tiger), (.hunt, 2.9, .tiger)]
        return PawRenderer.image(size: CGSize(width: cell.width * CGFloat(moments.count), height: cell.height * 4), pixelScale: 1) { context in
            for (row, edge) in Edge.allCases.enumerated() {
                for (column, (act, time, coat)) in moments.enumerated() {
                    let tile = CGRect(x: CGFloat(column) * cell.width, y: CGFloat(row) * cell.height, width: cell.width, height: cell.height)
                    let origin = switch edge {
                    case .top: CGPoint(x: tile.midX, y: tile.minY)
                    case .bottom: CGPoint(x: tile.midX, y: tile.maxY)
                    case .left: CGPoint(x: tile.minX, y: tile.midY)
                    case .right: CGPoint(x: tile.maxX, y: tile.midY)
                    }
                    var visitor = player(act, from: edge)
                    while visitor.time < time { visitor.advance(1.0 / 60, cursor: CGPoint(x: 50, y: 130)) }
                    context.saveGState()
                    context.clip(to: tile)
                    context.setFillColor(CGColor(gray: (row + column).isMultiple(of: 2) ? 0.95 : 0.86, alpha: 1))
                    context.fill(tile)
                    let transform = CGAffineTransform(translationX: origin.x, y: origin.y).rotated(by: edge.angle).scaledBy(x: coat.size, y: coat.size)
                    for drawing in visitor.drawings(Look(coat: coat, style: .chubby), in: transform) { PawRenderer.draw(drawing, in: context, scale: coat.size) }
                    context.restoreGState()
                }
            }
        }
    }

    /// Every gift, large, and as it looks in the diary.
    private static func giftSheet() -> CGImage {
        let cell = 150.0
        return PawRenderer.image(size: CGSize(width: cell * CGFloat(Gift.allCases.count), height: cell * 1.4), pixelScale: 1) { context in
            context.setFillColor(CGColor(gray: 0.9, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 2000, height: 400))
            for (i, gift) in Gift.allCases.enumerated() {
                let x = (CGFloat(i) + 0.5) * cell
                for (y, size) in [(cell / 2, 2.6), (cell * 1.2, 0.8)] as [(CGFloat, CGFloat)] {
                    PawRenderer.draw(GiftArtist.shapes(gift, transform: CGAffineTransform(translationX: x, y: y).scaledBy(x: size, y: size)),
                                     in: context, lift: 0.1)
                }
            }
        }
    }

    /// A theft up close: open, closed, pulling and nearly gone, with a different
    /// paw from each edge.
    private static func gripSheet() -> CGImage {
        let cell = CGSize(width: 330, height: 330), times = [3.3, 3.7, 4.3, 4.7, 4.85]
        return PawRenderer.image(size: CGSize(width: cell.width * CGFloat(times.count), height: cell.height * 4), pixelScale: 1) { context in
            for (row, edge) in Edge.allCases.enumerated() {
                for (column, time) in times.enumerated() {
                    let tile = CGRect(x: CGFloat(column) * cell.width, y: CGFloat(row) * cell.height, width: cell.width, height: cell.height)
                    var thief = player(.theft([.key, .mouse, .feather, .button][row]), from: edge)
                    while thief.time < time { thief.advance(1.0 / 240, cursor: CGPoint(x: 0, y: 600)) }
                    let origin = switch edge {
                    case .top: CGPoint(x: tile.midX, y: tile.minY)
                    case .bottom: CGPoint(x: tile.midX, y: tile.maxY)
                    case .left: CGPoint(x: tile.minX, y: tile.midY)
                    case .right: CGPoint(x: tile.maxX, y: tile.midY)
                    }
                    context.saveGState()
                    context.clip(to: tile)
                    context.setFillColor(CGColor(gray: (row + column).isMultiple(of: 2) ? 0.95 : 0.86, alpha: 1))
                    context.fill(tile)
                    let look = Look(coat: [.ginger, .lilac, .calico, .tuxedo][row], style: PawStyle.allCases[row])
                    let transform = CGAffineTransform(translationX: origin.x, y: origin.y).rotated(by: edge.angle).scaledBy(x: 1.4, y: 1.4)
                    for drawing in thief.drawings(look, in: transform) { PawRenderer.draw(drawing, in: context, scale: 1.4) }
                    context.restoreGState()
                }
            }
        }
    }

    /// Washing, stalking and sneezing, from every edge.
    private static func washSheet() -> CGImage {
        let cell = CGSize(width: 260, height: 240), times = [0.7, 1.2, 1.4, 2.4, 2.7, 4.9]
        return PawRenderer.image(size: CGSize(width: cell.width * CGFloat(times.count + 4), height: cell.height * 4), pixelScale: 1) { context in
            for (row, edge) in Edge.allCases.enumerated() {
                for column in 0..<times.count + 4 {
                    let tile = CGRect(x: CGFloat(column) * cell.width, y: CGFloat(row) * cell.height, width: cell.width, height: cell.height)
                    let isWash = column < times.count
                    var player = player(isWash ? .wash : column < times.count + 2 ? .hunt : .face(.sneezy), from: edge)
                    while player.time < (isWash ? times[column] : [0.6, 1.6, 2.65, 2.95][column - times.count]) {
                        player.advance(1.0 / 60, cursor: CGPoint(x: 100, y: 200))
                    }
                    let origin = switch edge {
                    case .top: CGPoint(x: tile.midX, y: tile.minY)
                    case .bottom: CGPoint(x: tile.midX, y: tile.maxY)
                    case .left: CGPoint(x: tile.minX, y: tile.midY)
                    case .right: CGPoint(x: tile.maxX, y: tile.midY)
                    }
                    context.saveGState()
                    context.clip(to: tile)
                    context.setFillColor(CGColor(gray: (row + column).isMultiple(of: 2) ? 0.95 : 0.86, alpha: 1))
                    context.fill(tile)
                    let look = Look(coat: Coat.allCases[(row * 3 + column / 6) % Coat.allCases.count], style: .jelly, costume: row == 3 ? .santa : nil)
                    for drawing in player.drawings(look, in: CGAffineTransform(translationX: origin.x, y: origin.y).rotated(by: edge.angle)) {
                        PawRenderer.draw(drawing, in: context)
                    }
                    context.restoreGState()
                }
            }
        }
    }

    /// A big display at half size, with everything at its default size and as
    /// far out as it goes. Close-ups can't tell you when an arm is too long.
    private static func tuckSheet() -> CGImage {
        // From above with and without its face, dressed up, and from every other edge.
        let rows: [(Edge, Bool, Look)] = [
            (.top, false, Look(coat: .socks, style: .chubby)), (.top, true, Look(coat: .socks, style: .chubby)),
            (.top, false, Look(coat: .tuxedo, style: .fluffy, costume: .santa)), (.top, true, Look(coat: .calico, style: .jelly, costume: .santa)),
            (.bottom, false, Look(coat: .ginger, style: .mochi)), (.left, false, Look(coat: .ginger, style: .mochi)),
            (.right, false, Look(coat: .ginger, style: .mochi)),
        ]
        let columns = 12, cell = CGSize(width: 300, height: 290), shrink = 0.5
        let size = CGSize(width: cell.width * shrink * CGFloat(columns), height: cell.height * shrink * CGFloat(rows.count))
        return PawRenderer.image(size: size, pixelScale: 1) { context in
            context.scaleBy(x: shrink, y: shrink)
            for (row, (edge, showsFace, look)) in rows.enumerated() {
                var rng = SeededGenerator(seed: 11)
                var player = TuckPlayer(edge: edge, toward: CGPoint(x: 60, y: 200), showsFace: showsFace, temperament: .feline, using: &rng)
                for column in 0..<columns {
                    while player.time < Double(column) * (showsFace ? 0.45 : 0.29) + (showsFace ? 0.8 : 0.2) { player.advance(1.0 / 240, cursor: CGPoint(x: 300, y: 500)) }
                    let tile = CGRect(x: CGFloat(column) * cell.width, y: CGFloat(row) * cell.height, width: cell.width, height: cell.height)
                    let origin = switch edge {
                    case .top: CGPoint(x: tile.midX, y: tile.minY)
                    case .bottom: CGPoint(x: tile.midX, y: tile.maxY)
                    case .left: CGPoint(x: tile.minX, y: tile.midY)
                    case .right: CGPoint(x: tile.maxX, y: tile.midY)
                    }
                    context.saveGState()
                    context.clip(to: tile)
                    context.setFillColor(CGColor(gray: column.isMultiple(of: 2) ? 0.95 : 0.9, alpha: 1))
                    context.fill(tile)
                    for drawing in player.drawings(look, in: CGAffineTransform(translationX: origin.x, y: origin.y).rotated(by: edge.angle)) {
                        PawRenderer.draw(drawing, in: context)
                    }
                    context.restoreGState()
                }
            }
        }
    }

    /// All of the cat going to bed: the long way, the short way, and out again. Every row has a coat of its own.
    private static func napSheet(_ nap: Nap) -> CGImage {
        let cell = CGSize(width: 368, height: 400), columns = 8
        let rows: [(isShort: Bool, from: Double, every: Double, look: Look, hasCushion: Bool)] = [
            (false, 0.6, 1.3, Look(coat: .socks, style: .jelly), false), (false, 11, 1.4, Look(coat: .calico, style: .jelly), false),
            (true, 0.3, 0.6, Look(coat: .tuxedo, style: .jelly), true), (true, 5.4, 0.6, Look(coat: .ginger, style: .jelly, costume: .santa), true),
        ]
        return PawRenderer.image(size: CGSize(width: cell.width * CGFloat(columns), height: cell.height * CGFloat(rows.count)), pixelScale: 0.75) { context in
            for (i, row) in rows.enumerated() {
                var cat = Napper(nap, isShort: row.isShort, seed: 3)
                for column in 0..<columns {
                    let time = row.from + Double(column) * row.every, tile = CGRect(x: CGFloat(column) * cell.width, y: CGFloat(i) * cell.height, width: cell.width, height: cell.height)
                    while cat.time < time {
                        // Up again at the end of the last row
                        if i == rows.count - 1, cat.time > 8 { cat.leave() }
                        cat.advance(1.0 / 60, cursor: CGPoint(x: 2000, y: 0))
                    }
                    context.saveGState()
                    context.clip(to: tile)
                    context.setFillColor(CGColor(gray: (i + column).isMultiple(of: 2) ? 0.95 : 0.88, alpha: 1))
                    context.fill(tile)
                    let place = CGAffineTransform(translationX: tile.minX + Corner.reach.left, y: tile.maxY - NapArtist.floor(onCushion: row.hasCushion))
                    for drawing in NapArtist.drawings(of: cat, row.look, onCushion: row.hasCushion, in: place) { PawRenderer.draw(drawing, in: context) }
                    context.restoreGState()
                }
            }
        }
    }

    private static func wholeScreen() -> CGImage {
        let display = CGRect(x: 0, y: 0, width: 3840, height: 1620), scale = Preferences.Default.size
        let guests: [(Act, Edge, CGPoint, Double)] = [
            (.move(.boop), .top, CGPoint(x: 700, y: 1620), 1.3), (.wash, .top, CGPoint(x: 1300, y: 1620), 2), (.gift(.key), .top, CGPoint(x: 1900, y: 1620), 1.2),
            (.yarn, .top, CGPoint(x: 2500, y: 1620), 1.9), (.tail, .top, CGPoint(x: 3200, y: 1620), 2), (.hunt, .left, CGPoint(x: 0, y: 800), 1.8),
            (.face(.sneezy), .right, CGPoint(x: 3840, y: 800), 2.6), (.move(.stretch), .bottom, CGPoint(x: 700, y: 0), 1.7),
            (.hunt, .bottom, CGPoint(x: 1300, y: 0), 2.9), (.face(.curious), .bottom, CGPoint(x: 1900, y: 0), 2.6), (.move(.chase), .bottom, CGPoint(x: 2500, y: 0), 1),
            (.wash, .bottom, CGPoint(x: 3200, y: 0), 2),
        ]
        return PawRenderer.image(size: CGSize(width: 1920, height: 810), pixelScale: 1) { context in
            context.setFillColor(CGColor(gray: 0.92, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 1920, height: 810))
            for (act, edge, origin, time) in guests {
                let perch = Perch(edge: edge, origin: origin, display: display)
                var player = player(act, from: edge)
                while player.time < time { player.advance(1.0 / 60, cursor: CGPoint(x: 120, y: 700)) }
                let transform = perch.transform(into: display, scale: scale).concatenating(CGAffineTransform(scaleX: 0.5, y: 0.5))
                for drawing in player.drawings(Look(coat: .ginger, style: .chubby), in: transform) { PawRenderer.draw(drawing, in: context, scale: 0.5) }
            }
        }
    }

    /// Every coat's face, tail and paw, in every costume.
    private static func wardrobe() -> CGImage {
        let cell = CGSize(width: 340, height: 190)
        return PawRenderer.image(size: CGSize(width: cell.width * 4, height: cell.height * CGFloat(Coat.allCases.count)), pixelScale: 1) { context in
            for (row, coat) in Coat.allCases.enumerated() {
                for (column, costume) in ([nil] + Costume.allCases).enumerated() {
                    let tile = CGRect(x: CGFloat(column) * cell.width, y: CGFloat(row) * cell.height, width: cell.width, height: cell.height)
                    context.saveGState()
                    context.clip(to: tile)
                    context.setFillColor(CGColor(gray: (row + column).isMultiple(of: 2) ? 0.95 : 0.84, alpha: 1))
                    context.fill(tile)
                    let look = Look(coat: coat, style: .jelly, costume: costume)
                    var rng = SeededGenerator(seed: 4)
                    var face: any Visitor = FacePlayer(.curious, edge: .bottom, temperament: .feline, using: &rng)
                    var tail: any Visitor = TailPlayer(temperament: .feline, using: &rng)
                    while face.time < 2.6 { face.advance(1.0 / 60, cursor: CGPoint(x: -60, y: 160)) }
                    while tail.time < 1.1 { tail.advance(1.0 / 60, cursor: CGPoint(x: 400, y: 400)) }
                    let pose = Pose(x: 0, y: 105, wrist: 0.15, splay: 1, lift: 0.5, claws: 1)
                    let drawings = face.drawings(look, in: CGAffineTransform(translationX: tile.minX + 95, y: tile.maxY).rotated(by: .pi))
                        + tail.drawings(look, in: CGAffineTransform(translationX: tile.minX + 232, y: tile.minY - 45))
                        + [Drawing(shapes: PawArtist.shapes(for: pose, coat: coat, style: .jelly, costume: costume,
                                                            transform: .init(translationX: tile.minX + 292, y: tile.minY)), lift: 0.5)]
                    for drawing in drawings { PawRenderer.draw(drawing, in: context) }
                    context.restoreGState()
                }
            }
        }
    }

    /// Where the pretend cursor is; it wanders during a chase.
    private static func cursor(for move: Move, at time: Double) -> CGPoint {
        guard move == .chase else { return CGPoint(x: 90, y: 230) }
        return CGPoint(x: 10 + 120 * sin(time * 1.5), y: 215 + 45 * cos(time * 2.3))
    }

    /// Walls for the yarn, as big as a tile of a filmstrip.
    private static let room = CGRect(x: -150, y: 0, width: 300, height: 320)

    private static func player(_ act: Act, from edge: Edge = .top) -> any Visitor {
        var rng = SeededGenerator(seed: 11)
        return act.visitor(from: edge, in: room, toward: CGPoint(x: 70, y: 200), temperament: .feline, using: &rng)
    }

    private static func player(_ scene: Scene) -> any Visitor {
        guard case let .move(move) = scene.act, let whim = scene.whim else { return player(scene.act) }
        var rng = SeededGenerator(seed: 11)
        return PerformancePlayer(whim(Choreography.perform(move, using: &rng)), temperament: .feline)
    }

    private static func duration(of scene: Scene) -> Double {
        var player = player(scene)
        while !player.isFinished, player.time < 30 { scene.advance(&player, 1.0 / 60) }
        return player.time
    }

    private static func filmstrip(_ scene: Scene) -> CGImage {
        let frames = 24, columns = 12
        let cell = CGSize(width: 300, height: 320), shrink = 0.5
        let step = duration(of: scene) / Double(frames)
        let size = CGSize(width: cell.width * shrink * CGFloat(columns), height: cell.height * shrink * CGFloat(frames / columns))
        return PawRenderer.image(size: size, pixelScale: 1) { context in
            var player = player(scene)
            context.scaleBy(x: shrink, y: shrink)
            for frame in 0..<frames {
                while player.time < Double(frame) * step {
                    scene.advance(&player, 1.0 / 240)
                }
                let tile = CGRect(x: CGFloat(frame % columns) * cell.width, y: CGFloat(frame / columns) * cell.height,
                                  width: cell.width, height: cell.height)
                context.saveGState()
                context.clip(to: tile)
                context.setFillColor(CGColor(gray: frame.isMultiple(of: 2) ? 0.95 : 0.9, alpha: 1))
                context.fill(tile)
                draw(player, coat: .ginger, style: .chubby, costume: scene.costume, origin: CGPoint(x: tile.midX, y: tile.minY),
                     cursor: scene.showsCursor ? player.hold ?? scene.cursor(at: player.time) : nil,
                     scale: 1, in: context)
                context.restoreGState()
            }
        }
    }

    private static func draw(_ player: any Visitor, coat: Coat, style: PawStyle, costume: Costume? = nil, origin: CGPoint, cursor: CGPoint?,
                             scale: CGFloat, in context: CGContext) {
        let transform = CGAffineTransform(translationX: origin.x, y: origin.y).scaledBy(x: scale, y: scale)
        for drawing in player.drawings(Look(coat: coat, style: style, costume: costume), in: transform) {
            PawRenderer.draw(drawing, in: context, scale: scale)
        }
        guard let cursor else { return }
        let arrow = CGMutablePath()
        arrow.addLines(between: [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 17), CGPoint(x: 4, y: 13.2), CGPoint(x: 7, y: 20),
                                 CGPoint(x: 9.7, y: 18.8), CGPoint(x: 6.8, y: 12.2), CGPoint(x: 12, y: 12)])
        arrow.closeSubpath()
        context.saveGState()
        context.translateBy(x: origin.x + cursor.x * scale, y: origin.y + cursor.y * scale)
        context.addPath(arrow)
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.setStrokeColor(CGColor(gray: 1, alpha: 1))
        context.setLineWidth(1.4)
        context.drawPath(using: .fillStroke)
        context.restoreGState()
    }

    // MARK: Animated demo

    private static func writeDemo(to url: URL) throws {
        let size = CGSize(width: 480, height: 300)
        let rate = 25.0
        var images: [CGImage] = []
        let rub: (Double) -> CGPoint = { CGPoint(x: $0 < 3.4 ? 26 * sin($0 * 12) : 150, y: $0 < 3.4 ? 66 : 230) }
        let scenes: [(Scene, Look)] = [
            (Scene(.hunt), Look(coat: .ginger, style: .fluffy)),
            (Scene(.yarn, hand: { _ in CGPoint(x: 205, y: 262) }), Look(coat: .socks, style: .chubby)),
            (Scene(.gift(.key), hand: { CGPoint(x: max(150 - max($0 - 1.5, 0) * 130, 6), y: 230 - min(max($0 - 1.5, 0), 1) * 50) }, clicks: [3.4]),
             Look(coat: .lilac, style: .mochi)),
            (Scene(.treat), Look(coat: .marmalade, style: .jelly)),
            (Scene(.face(.happy)), Look(coat: .marmalade, style: .jelly)),
            (Scene(.wash), Look(coat: .tuxedo, style: .jelly)),
            (Scene(.face(.happy), hand: rub), Look(coat: .calico, style: .mochi)),
        ]
        for (scene, look) in scenes {
            var player = player(scene.act)
            if var yarn = player as? YarnPlayer {
                yarn.playtime = 4.5
                player = yarn
            }
            while !player.isFinished, player.time < 9 {
                images.append(PawRenderer.image(size: size, pixelScale: 1) { context in
                    context.setFillColor(Tint(0xE9EDF2).cgColor)
                    context.fill(CGRect(origin: .zero, size: size))
                    draw(player, coat: look.coat, style: look.style, origin: CGPoint(x: 240, y: 0),
                         cursor: scene.showsCursor ? scene.cursor(at: player.time) : nil, scale: 1, in: context)
                })
                scene.advance(&player, 1 / rate)
            }
        }
        guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, images.count, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationSetProperties(file, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for image in images {
            CGImageDestinationAddImage(file, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1 / rate]] as CFDictionary)
        }
        guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }
    }

    // MARK: App icon

    static func icon(pixels: Int) -> CGImage {
        PawRenderer.image(size: CGSize(width: 1024, height: 1024), pixelScale: CGFloat(pixels) / 1024) { context in
            let plate = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                               cornerWidth: 185, cornerHeight: 185, transform: nil)
            context.addPath(plate)
            context.clip()
            context.setFillColor(Tint(0xA9D6F5).cgColor)
            context.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
            // Mochi has the heart, which is upright when the paw hangs down.
            let transform = CGAffineTransform(translationX: 495, y: 100).scaledBy(x: 7, y: 7)
            PawRenderer.draw(PawArtist.shapes(for: Pose(x: 3, y: 60, wrist: 0.1, splay: 0.7), coat: .ginger, style: .mochi, transform: transform),
                             in: context, scale: CGFloat(pixels) / 1024 * 6)
        }
    }

    static func write(_ image: CGImage, to url: URL) throws {
        guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(file, image, nil)
        guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }
    }
}
