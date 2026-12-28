import CoreGraphics
import Foundation
import ImageIO
import simd

/// `CatPaw render-designs <folder>`: the designs being tried out, side by side.
extension PreviewRenderer {
    static func renderDesigns(to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for kind in Design.Kind.allCases { try write(designSheet(kind), to: folder.appending(path: "\(kind.rawValue).png")) }
        for kind in Design.Kind.offered { try write(stateSheet(kind), to: folder.appending(path: "\(kind.rawValue)-states.png")) }
        try write(thingSheet(), to: folder.appending(path: "things.png"))
        try writeParade(to: folder.appending(path: "parade.gif"))
    }

    /// All of them doing the same things at the same time.
    private static func writeParade(to url: URL) throws {
        let cell = CGSize(width: 230, height: 250), rate = 20.0, kinds = Design.Kind.allCases
        let size = CGSize(width: cell.width * CGFloat(kinds.count), height: cell.height)
        var images: [CGImage] = []
        for act in [Act.hunt, .move(.wave), .wash, .tail] {
            var rng = SeededGenerator(seed: 11)
            var player = act.visitor(from: .top, in: CGRect(x: -115, y: 0, width: 230, height: 250), toward: CGPoint(x: 60, y: 180),
                                     temperament: .feline, using: &rng)
            while !player.isFinished, player.time < 5 {
                images.append(PawRenderer.image(size: size, pixelScale: 1) { context in
                    for (i, kind) in kinds.enumerated() {
                        let tile = CGRect(x: CGFloat(i) * cell.width, y: 0, width: cell.width, height: cell.height)
                        context.saveGState()
                        context.clip(to: tile)
                        context.setFillColor(Tint(i.isMultiple(of: 2) ? 0xE9EDF2 : 0xDCE2EA).cgColor)
                        context.fill(tile)
                        for drawing in player.drawings(Look(coat: .ginger, style: .chubby, design: Design(kind: kind)),
                                                       in: .init(translationX: tile.midX, y: 0)) { PawRenderer.draw(drawing, in: context) }
                        context.restoreGState()
                    }
                })
                player.advance(1 / rate, cursor: CGPoint(x: 60 + 40 * sin(player.time * 2), y: 190))
            }
        }
        guard let file = CGImageDestinationCreateWithURL(url as CFURL, "com.compuserve.gif" as CFString, images.count, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationSetProperties(file, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for image in images {
            CGImageDestinationAddImage(file, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1 / rate]] as CFDictionary)
        }
        guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }
    }

    /// Everything a head and a paw can do, one thing at a time.
    static func stateSheet(_ kind: Design.Kind) -> CGImage {
        func face(gaze: CGPoint = .zero, open: Double = 1, pupil: Double = 1, ears: Double = 1) -> FacePose {
            FacePose(gaze: gaze, open: open, pupil: pupil, ears: ears)
        }
        let heads: [HeadPose] = [
            HeadPose(face: face()), HeadPose(face: face(gaze: .init(x: -1, y: 0))), HeadPose(face: face(gaze: .init(x: 1, y: 0))),
            HeadPose(face: face(gaze: .init(x: 0, y: -1))), HeadPose(face: face(gaze: .init(x: 0, y: 1))), HeadPose(face: face(open: 1.25, pupil: 0.5)),
            HeadPose(face: face(open: 1.1, pupil: 1.25, ears: -0.2)),
            HeadPose(face: face(open: 0.8)), HeadPose(face: face(open: 0.6)), HeadPose(face: face(open: 0.4)), HeadPose(face: face(open: 0.2)),
            HeadPose(face: face(open: 0)), HeadPose(face: face(open: 0), isContent: true), HeadPose(face: face(open: 0), isContent: true, showsTongue: true),
            HeadPose(face: face(open: 0.42, pupil: 0.55, ears: -1)), HeadPose(face: face(ears: 0.3), showsTongue: true),
            HeadPose(face: face(ears: 0.4), yawn: 0.1), HeadPose(face: face(open: 0.3, ears: 0), yawn: 0.25), HeadPose(face: face(open: 0, ears: -0.3), yawn: 0.45),
            HeadPose(face: face(open: 0, ears: -0.5), yawn: 0.7), HeadPose(face: face(open: 0, ears: -0.7), yawn: 1),
        ]
        let paws = [Pose(y: 150, splay: -1.2), Pose(y: 150), Pose(y: 150, splay: 1.3, lift: 1), Pose(y: 150, squash: 0.8, claws: 1),
                    Pose(x: -50, y: 140, wrist: -0.5, bow: 0.8), Pose(x: 60, y: 130, wrist: 0.8, bow: -0.8, claws: 0.5), Pose(x: 90, y: 60, wrist: 0.4)]
        let cell = CGSize(width: 210, height: 220), columns = 7
        return PawRenderer.image(size: CGSize(width: cell.width * CGFloat(columns), height: cell.height * 7)) { context in
            context.setFillColor(CGColor(gray: 0.93, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: cell.width * CGFloat(columns), height: cell.height * 7))
            let design = Design(kind: kind)
            for i in 0..<(columns * 7) {
                let tile = CGRect(x: CGFloat(i % columns) * cell.width, y: CGFloat(i / columns) * cell.height, width: cell.width, height: cell.height)
                let middle = CGAffineTransform(translationX: tile.midX, y: tile.midY + 18), top = CGAffineTransform(translationX: tile.midX, y: tile.minY)
                context.saveGState()
                context.clip(to: tile)
                switch i {
                case ..<21: PawRenderer.draw(Drawing(shapes: design.face(for: heads[i], transform: middle), lift: 0.5), in: context)
                case ..<27:
                    let worn = Costume.allCases[(i - 21) % 3], head = heads[i < 24 ? 0 : 14]
                    PawRenderer.draw(Drawing(shapes: design.face(for: head, costume: worn, transform: middle), lift: 0.5), in: context)
                case 27:
                    PawRenderer.draw(Drawing(shapes: design.face(for: heads[12], transform: middle), lift: 0.5), in: context)
                    PawRenderer.draw(Drawing(shapes: design.tongue(toward: 1, reach: 1, transform: middle), lift: nil), in: context)
                default:
                    let pose = paws[i % columns]
                    PawRenderer.draw(Drawing(shapes: design.paw(for: pose, shoulder: 0, costume: 35..<42 ~= i ? .santa : nil, palmDown: i >= 42, transform: top), lift: pose.lift), in: context)
                }
                context.restoreGState()
            }
        }
    }

    /// Toys and gifts of the picture cats: on their own, as big as they get, and in play, on light and on dark.
    static func thingSheet() -> CGImage {
        let cell = CGSize(width: 240, height: 270), scenes: [(Act, Double, Double?)] = [
            (.treat, 1.1, nil), (.gift(.key), 0.7, nil), (.yarn, 4.5, nil), (.gift(.mouse), 0.9, nil), (.gift(.shell), 2.6, 2.1), (.laser, 1.7, nil),
        ]
        return PawRenderer.image(size: CGSize(width: cell.width * 6, height: 220 + cell.height * 4)) { context in
            for half in 0..<2 {
                context.setFillColor(CGColor(gray: half == 0 ? 0.95 : 0.14, alpha: 1))
                context.fill(CGRect(x: 0, y: CGFloat(half) * 110, width: cell.width * 6, height: 110))
                var x: CGFloat = 12
                for name in ["fish"] + Gift.allCases.map({ "gift-\($0.rawValue)" }) + ["heart"] {
                    guard let thing = PictureThings[name] else { continue }
                    var canvas = Canvas(transform: CGAffineTransform(translationX: x - thing.frame.minX * 1.6, y: 55 + CGFloat(half) * 110).scaledBy(x: 1.6, y: 1.6))
                    canvas.add(thing)
                    PawRenderer.draw(Drawing(shapes: canvas.shapes, lift: 0.1), in: context)
                    x += thing.frame.width * 1.6 + 18
                }
                for color in 0..<4 {
                    let turn = simd_quatd(angle: 0.6 + Double(color) * 1.3, axis: simd_normalize(SIMD3(1, 1, 0.3)))
                    PawRenderer.draw(Drawing(shapes: PictureThings.ball(at: CGPoint(x: 1050 + CGFloat(color) * 105, y: 55 + CGFloat(half) * 110), radius: Yarn.radius * 1.6,
                                                                        turn: turn, color: color, .identity), lift: 0.15), in: context)
                }
            }
            for row in 0..<4 {
                let look = Look(coat: .ginger, style: .chubby, design: Design(kind: Design.Kind.offered[row % 2]))
                for (column, (act, time, click)) in scenes.enumerated() {
                    let tile = CGRect(x: CGFloat(column) * cell.width, y: 220 + CGFloat(row) * cell.height, width: cell.width, height: cell.height)
                    context.saveGState()
                    context.clip(to: tile)
                    context.setFillColor(CGColor(gray: row < 2 ? 0.95 : 0.14, alpha: 1))
                    context.fill(tile)
                    var rng = SeededGenerator(seed: UInt64(5 + column)), cursor = CGPoint(x: act == .yarn ? -75 : 30, y: 190)
                    var player = act.visitor(from: .top, in: CGRect(x: -120, y: 0, width: 240, height: 270), toward: cursor, temperament: .feline, using: &rng)
                    var isClicked = click == nil
                    while player.time < time, !player.isFinished {
                        if let click, player.time > click, !isClicked, let gift = player as? GiftPlayer {
                            cursor = gift.spot
                            player.poke(at: cursor)
                            isClicked = true
                        }
                        player.advance(1.0 / 60, cursor: cursor)
                    }
                    for drawing in player.drawings(look, in: .init(translationX: tile.midX, y: tile.minY)) { PawRenderer.draw(drawing, in: context) }
                    context.restoreGState()
                }
            }
        }
    }

    private static let sheetScale: CGFloat = 2

    /// The same moments for every design, a colorway to a row: on white, on grey and on black.
    private static func designSheet(_ kind: Design.Kind) -> CGImage {
        let cell = CGSize(width: 230, height: 210)
        let faces: [(FaceMood, Double, Edge)] = [(.curious, 2.6, .top), (.happy, 0.8, .bottom), (.grumpy, 1.9, .bottom), (.sleepy, 3.1, .top), (.curious, 2.6, .left)]
        let poses = [Pose(y: 44, splay: -0.4), Pose(x: 6, y: 140, wrist: 0.3, bow: 0.3, splay: 1, lift: 0.8),
                     Pose(x: 30, y: 130, wrist: -0.2, bow: -0.5, splay: -0.8, squash: 0.86, claws: 1)]
        let columns = faces.count + poses.count + 2
        return PawRenderer.image(size: CGSize(width: cell.width * CGFloat(columns), height: cell.height * 3), pixelScale: sheetScale) { context in
            for row in 0..<3 {
                let look = Look(coat: .ginger, style: .chubby, design: Design(kind: kind, colorway: row))
                for column in 0..<columns {
                    let tile = CGRect(x: CGFloat(column) * cell.width, y: CGFloat(row) * cell.height, width: cell.width, height: cell.height)
                    context.saveGState()
                    context.clip(to: tile)
                    context.setFillColor(CGColor(gray: [0.98, 0.84, 0.13][row], alpha: 1))
                    context.fill(tile)
                    let drawings: [Drawing]
                    if column < faces.count {
                        let (mood, time, edge) = faces[column]
                        var rng = SeededGenerator(seed: 4)
                        var player = FacePlayer(mood, edge: edge, temperament: .feline, using: &rng)
                        while player.time < time { player.advance(1.0 / 60, cursor: CGPoint(x: 150, y: 190)) }
                        let origin = switch edge {
                        case .top: CGPoint(x: tile.midX, y: tile.minY)
                        case .bottom: CGPoint(x: tile.midX, y: tile.maxY)
                        default: CGPoint(x: tile.minX, y: tile.midY)
                        }
                        drawings = player.drawings(look, in: CGAffineTransform(translationX: origin.x, y: origin.y).rotated(by: edge.angle))
                    } else if column < faces.count + poses.count {
                        let pose = poses[column - faces.count]
                        drawings = [Drawing(shapes: look.design!.paw(for: pose, shoulder: 0, transform: .init(translationX: tile.midX, y: tile.minY)), lift: pose.lift)]
                    } else if column == columns - 1 {
                        var rng = SeededGenerator(seed: 4)
                        var gift = GiftPlayer(.key, edge: .top, temperament: .feline, using: &rng)
                        while gift.time < 1.2 { gift.advance(1.0 / 60, cursor: CGPoint(x: 400, y: 400)) }
                        drawings = gift.drawings(look, in: .init(translationX: tile.midX, y: tile.minY))
                    } else {
                        var rng = SeededGenerator(seed: 4)
                        var tail = TailPlayer(temperament: .feline, using: &rng)
                        while tail.time < 1.6 { tail.advance(1.0 / 60, cursor: CGPoint(x: 400, y: 400)) }
                        drawings = tail.drawings(look, in: .init(translationX: tile.midX, y: tile.minY))
                    }
                    for drawing in drawings { PawRenderer.draw(drawing, in: context, scale: sheetScale) }
                    context.restoreGState()
                }
            }
        }
    }
}
