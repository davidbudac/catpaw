import Shim

// What the page calls. Numbers in, and a buffer of floats out; `cat.js` reads it.

nonisolated(unsafe) private var stages: [WebStage] = []
nonisolated(unsafe) private var output = Output()

/// Every drawing: height, opacity, bounds, how many shapes, the path it is clipped to (nothing if it
/// isn't) and the shapes; every shape: colour, pen and path; every path: operations and their points.
private struct Output {
    private(set) var floats = UnsafeMutableBufferPointer<Float>.allocate(capacity: 1 << 16)
    private(set) var count = 0

    mutating func add(_ value: Double) {
        if count == floats.count {
            let more = UnsafeMutableBufferPointer<Float>.allocate(capacity: floats.count * 2)
            for i in 0..<count { more[i] = floats[i] }
            floats.deallocate()
            floats = more
        }
        floats[count] = Float(value)
        count += 1
    }

    mutating func write(_ drawings: [Drawing]) -> Int32 {
        count = 0
        add(Double(drawings.count))
        for drawing in drawings {
            var low = SIMD2(repeating: Double.infinity), high = -low
            for shape in drawing.shapes {
                let pen = (shape.path.pen?.width ?? 0) / 2
                for p in shape.path.points {
                    low = pointwiseMin(low, SIMD2(p.x - pen, p.y - pen))
                    high = pointwiseMax(high, SIMD2(p.x + pen, p.y + pen))
                }
            }
            if let clip = drawing.clip {
                // Nothing shows outside of it.
                low = pointwiseMax(low, clip.points.reduce(SIMD2(repeating: .infinity)) { pointwiseMin($0, SIMD2($1.x, $1.y)) })
                high = pointwiseMin(high, clip.points.reduce(SIMD2(repeating: -.infinity)) { pointwiseMax($0, SIMD2($1.x, $1.y)) })
            }
            for value in [drawing.lift.map { max($0, 0) } ?? -1, drawing.opacity, low.x, low.y, high.x, high.y, Double(drawing.shapes.count)] { add(value) }
            write(drawing.clip ?? CGPath())
            for shape in drawing.shapes {
                let tint = shape.tint, path = shape.path
                for value in [tint.r, tint.g, tint.b, tint.a, path.pen?.width ?? 0, path.pen?.isRound == false ? 1 : 0] { add(value) }
                write(path)
            }
        }
        return Int32(count)
    }

    private mutating func write(_ path: CGPath) {
        add(Double(path.ops.count))
        var i = 0
        for op in path.ops {
            add(Double(op.rawValue))
            for _ in 0..<op.count {
                add(path.points[i].x)
                add(path.points[i].y)
                i += 1
            }
        }
    }
}

private func gift(_ i: Int32) -> Gift { Gift.allCases[max(Int(i), 0) % Gift.allCases.count] }

private func act(_ i: Int32, _ which: Int32) -> Act? {
    guard i >= 0, i < Act.names.count else { return nil }
    return switch Act.names[Int(i)] {
    case "gift": .gift(gift(which))
    case "steal": .theft(gift(which))
    default: Act(name: Act.names[Int(i)])
    }
}

private func style(_ i: Int32) -> PawStyle? { PawStyle.allCases.indices.contains(Int(i)) ? PawStyle.allCases[Int(i)] : nil }
private func costume(_ i: Int32) -> Costume? { Costume.allCases.indices.contains(Int(i)) ? Costume.allCases[Int(i)] : nil }
private func coat(_ i: Int32) -> Coat { Coat.allCases[min(max(Int(i), 0), Coat.allCases.count - 1)] }

@_expose(wasm, "floats") @_cdecl("floats") func floats() -> UnsafeMutablePointer<Float> { output.floats.baseAddress! }

@_expose(wasm, "stage_new") @_cdecl("stage_new") func stageNew(_ seed: Double) -> Int32 {
    stages.append(WebStage(seed: UInt64(seed)))
    return Int32(stages.count - 1)
}

/// A notch without a width is no notch.
@_expose(wasm, "stage_screen") @_cdecl("stage_screen")
func stageScreen(_ id: Int32, _ width: Double, _ height: Double, _ notchX: Double, _ notchWidth: Double, _ notchHeight: Double) {
    let notch = CGRect(x: notchX, y: height - notchHeight, width: notchWidth, height: notchHeight)
    stages[Int(id)].display = Display(frame: CGRect(x: 0, y: 0, width: width, height: height), notch: notchWidth > 0 ? notch : nil)
}

@_expose(wasm, "stage_look") @_cdecl("stage_look")
func stageLook(_ id: Int32, _ which: Int32, _ paw: Int32, _ worn: Int32, _ size: Double, _ temper: Int32, _ isCalm: Int32, _ spot: Int32) {
    let stage = stages[Int(id)]
    stage.coat = coat(which)
    stage.style = style(paw)
    stage.costume = costume(worn)
    stage.size = size
    stage.temperament = Temperament.allCases[Int(temper) % Temperament.allCases.count]
    stage.isCalm = isCalm != 0
    stage.spot = HidingSpot.allCases[Int(spot) % HidingSpot.allCases.count]
    stage.repaint()
}

/// An act of -1 lets the cat choose an answer, and -2 something to do.
@_expose(wasm, "stage_perform") @_cdecl("stage_perform")
func stagePerform(_ id: Int32, _ what: Int32, _ which: Int32, _ x: Double, _ y: Double, _ hour: Int32) {
    let cursor = CGPoint(x: x, y: y)
    if what == -2 { return stages[Int(id)].idle(near: cursor, hour: Int(hour)) }
    stages[Int(id)].perform(act(what, which), at: cursor, hour: Int(hour))
}

@_expose(wasm, "stage_perform_from") @_cdecl("stage_perform_from")
func stagePerformFrom(_ id: Int32, _ what: Int32, _ which: Int32, _ edge: Int32, _ ox: Double, _ oy: Double, _ x: Double, _ y: Double) {
    guard let act = act(what, which) else { return }
    stages[Int(id)].perform(act, from: Edge.allCases[Int(edge)], CGPoint(x: ox, y: oy), cursor: CGPoint(x: x, y: y))
}

@_expose(wasm, "stage_sequel") @_cdecl("stage_sequel")
func stageSequel(_ id: Int32, _ x: Double, _ y: Double) { stages[Int(id)].playSequel(cursor: CGPoint(x: x, y: y)) }

/// 1 it is out, 2 something is left to see, 4 it purrs, 8 it holds the cursor,
/// 16 it will be back; from 256 on, what happened.
@_expose(wasm, "stage_tick") @_cdecl("stage_tick")
func stageTick(_ id: Int32, _ dt: Double, _ x: Double, _ y: Double, _ isPressed: Int32) -> Int32 {
    let stage = stages[Int(id)]
    stage.tick(dt, cursor: CGPoint(x: x, y: y), isPressed: isPressed != 0)
    var flags: Int32 = (stage.isPlaying ? 1 : 0) | (stage.isShowing ? 2 : 0) | (stage.isPurring ? 4 : 0) | (stage.hold != nil ? 8 : 0) | (stage.sequel != nil ? 16 : 0)
    for happening in stage.happenings { flags |= 256 << Int32(Happening.allCases.firstIndex(of: happening)!) }
    return flags
}

@_expose(wasm, "stage_hold_x") @_cdecl("stage_hold_x") func stageHoldX(_ id: Int32) -> Double { stages[Int(id)].hold?.x ?? 0 }
@_expose(wasm, "stage_hold_y") @_cdecl("stage_hold_y") func stageHoldY(_ id: Int32) -> Double { stages[Int(id)].hold?.y ?? 0 }
@_expose(wasm, "stage_scale") @_cdecl("stage_scale") func stageScale(_ id: Int32) -> Double { stages[Int(id)].scale }
@_expose(wasm, "stage_poke") @_cdecl("stage_poke") func stagePoke(_ id: Int32, _ x: Double, _ y: Double) { stages[Int(id)].poke(at: CGPoint(x: x, y: y)) }
@_expose(wasm, "stage_release") @_cdecl("stage_release") func stageRelease(_ id: Int32) { stages[Int(id)].release() }
@_expose(wasm, "stage_catches") @_cdecl("stage_catches") func stageCatches(_ id: Int32, _ x: Double, _ y: Double) -> Int32 { stages[Int(id)].catches(CGPoint(x: x, y: y)) ? 1 : 0 }
@_expose(wasm, "stage_clear") @_cdecl("stage_clear") func stageClear(_ id: Int32) { stages[Int(id)].clear() }
@_expose(wasm, "stage_draw") @_cdecl("stage_draw") func stageDraw(_ id: Int32) -> Int32 { output.write(stages[Int(id)].drawings()) }

// MARK: A corner to sleep in

nonisolated(unsafe) private var nooks: [WebNook] = []

@_expose(wasm, "nook_new") @_cdecl("nook_new") func nookNew() -> Int32 {
    nooks.append(WebNook())
    return Int32(nooks.count - 1)
}

@_expose(wasm, "nook_screen") @_cdecl("nook_screen")
func nookScreen(_ id: Int32, _ width: Double, _ height: Double) { nooks[Int(id)].screen = CGSize(width: width, height: height) }

@_expose(wasm, "nook_look") @_cdecl("nook_look")
func nookLook(_ id: Int32, _ which: Int32, _ paw: Int32, _ worn: Int32) {
    nooks[Int(id)].look = Look(coat: coat(which), style: style(paw) ?? .chubby, costume: costume(worn))
}

/// A nap of -1 lets the cat choose.
@_expose(wasm, "nook_lie") @_cdecl("nook_lie")
func nookLie(_ id: Int32, _ nap: Int32, _ corner: Int32, _ hasCushion: Int32, _ isShort: Int32, _ isCalm: Int32, _ scale: Double, _ seed: Double) {
    let nap = Nap.allCases.indices.contains(Int(nap)) ? Nap.allCases[Int(nap)] : nil
    nooks[Int(id)].lie(nap, isShort: isShort != 0, isCalm: isCalm != 0, corner: corner == 0 ? .left : .right, scale: scale,
                       hasCushion: hasCushion != 0, seed: UInt64(seed))
}

/// 1 it is there, 2 next to nothing moves; from 256 on, what happened.
@_expose(wasm, "nook_tick") @_cdecl("nook_tick")
func nookTick(_ id: Int32, _ dt: Double, _ x: Double, _ y: Double) -> Int32 {
    let nook = nooks[Int(id)], (isResting, happenings) = nook.tick(dt, cursor: CGPoint(x: x, y: y))
    var flags: Int32 = (nook.isOccupied ? 1 : 0) | (isResting ? 2 : 0)
    for happening in happenings { flags |= 256 << Int32(Happening.allCases.firstIndex(of: happening)!) }
    return flags
}

@_expose(wasm, "nook_poke") @_cdecl("nook_poke") func nookPoke(_ id: Int32, _ x: Double, _ y: Double) { nooks[Int(id)].poke(at: CGPoint(x: x, y: y)) }
@_expose(wasm, "nook_catches") @_cdecl("nook_catches") func nookCatches(_ id: Int32, _ x: Double, _ y: Double) -> Int32 { nooks[Int(id)].catches(CGPoint(x: x, y: y)) ? 1 : 0 }
@_expose(wasm, "nook_leave") @_cdecl("nook_leave") func nookLeave(_ id: Int32, _ isQuick: Int32) { nooks[Int(id)].leave(quickly: isQuick != 0) }
@_expose(wasm, "nook_clear") @_cdecl("nook_clear") func nookClear(_ id: Int32) { nooks[Int(id)].clear() }
@_expose(wasm, "nook_draw") @_cdecl("nook_draw") func nookDraw(_ id: Int32) -> Int32 { output.write(nooks[Int(id)].drawings()) }

// MARK: Pictures

/// How something looks after `time` seconds, coming from `edge` at the origin.
@_expose(wasm, "still") @_cdecl("still")
func still(_ what: Int32, _ which: Int32, _ edge: Int32, _ time: Double, _ x: Double, _ y: Double, _ seed: Double,
           _ fur: Int32, _ paw: Int32, _ worn: Int32, _ size: Double, _ tx: Double, _ ty: Double) -> Int32 {
    var rng = SeededGenerator(seed: UInt64(seed))
    let edge = Edge.allCases[Int(edge)], room = CGRect(x: -700, y: 0, width: 1400, height: 800)
    guard let act = act(what, which) else { return 0 }
    var player = act.visitor(from: edge, in: room, toward: CGPoint(x: x, y: y), temperament: .feline, using: &rng)
    while player.time < time, !player.isFinished { player.advance(1.0 / 120, cursor: CGPoint(x: x, y: y)) }
    let look = Look(coat: coat(fur), style: style(paw) ?? .chubby, costume: costume(worn))
    return output.write(player.drawings(look, in: CGAffineTransform(translationX: tx, y: ty).rotated(by: edge.angle).scaledBy(x: size, y: size)))
}

@_expose(wasm, "still_paw") @_cdecl("still_paw")
func stillPaw(_ fur: Int32, _ paw: Int32, _ worn: Int32, _ x: Double, _ y: Double, _ wrist: Double, _ bow: Double, _ splay: Double, _ lift: Double,
              _ palmDown: Int32, _ edge: Int32, _ size: Double, _ tx: Double, _ ty: Double) -> Int32 {
    let transform = CGAffineTransform(translationX: tx, y: ty).rotated(by: Edge.allCases[Int(edge)].angle).scaledBy(x: size, y: size)
    let shapes = PawArtist.shapes(for: Pose(x: x, y: y, wrist: wrist, bow: bow, splay: splay, lift: lift), coat: coat(fur), style: style(paw) ?? .chubby,
                                  costume: costume(worn), palmDown: palmDown != 0, transform: transform)
    return output.write([Drawing(shapes: shapes, lift: lift)])
}

@_expose(wasm, "still_gift") @_cdecl("still_gift")
func stillGift(_ which: Int32, _ turn: Double, _ size: Double, _ tx: Double, _ ty: Double) -> Int32 {
    let transform = CGAffineTransform(translationX: tx, y: ty).rotated(by: turn).scaledBy(x: size, y: size)
    return output.write([Drawing(shapes: GiftArtist.shapes(gift(which), transform: transform), lift: 0.1)])
}

/// Where the notch ends, if that is what it hides behind: nothing of it can show beside that.
@_expose(wasm, "stage_top") @_cdecl("stage_top") func stageTop(_ id: Int32) -> Double { stages[Int(id)].top }
@_expose(wasm, "stage_ball_x") @_cdecl("stage_ball_x") func stageBallX(_ id: Int32) -> Double { stages[Int(id)].ball?.x ?? -1 }
@_expose(wasm, "stage_ball_y") @_cdecl("stage_ball_y") func stageBallY(_ id: Int32) -> Double { stages[Int(id)].ball?.y ?? -1 }
