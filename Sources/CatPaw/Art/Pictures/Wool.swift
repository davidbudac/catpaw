import CoreGraphics
import simd

/// A ball of yarn, lit while it rolls: the wool turns, and the light stays where it is.
/// `scripts/wool.py` winds it.
final class Wool {
    /// How far the fluff goes, on a ball with a radius of 1.
    static let reach: Float = 1.1
    /// To a side: more than the smallest cat needs, and enough for the largest on a Retina display.
    private static let pixels = 64...208
    /// Of the cube that the surface is unfolded onto.
    private static let side = 192
    private static let shades = 256

    /// Which way each spot faces, and how bright it is.
    private let surface: [SIMD4<Float>]
    /// Where on the ball each pixel is, and how much the fluff glows there. For every size that was asked for.
    private var globes: [Int: [SIMD4<Float>]] = [:]
    /// From the deepest shadow to the brightest light, as pixels.
    private let dyes: [[UInt32]]
    private var last: (turn: simd_quatd, light: SIMD3<Float>, dye: Int, size: Int, image: CGImage)?

    init?(_ sheet: CGImage?, dyes tints: [Tint]) {
        let side = Self.side
        guard let sheet, sheet.width == side * 3, sheet.height == side * 4, sheet.bytesPerRow == sheet.width * 4,
              let data = sheet.dataProvider?.data, let bytes = CFDataGetBytePtr(data) else { return nil }
        func pixel(_ x: Int, _ y: Int) -> SIMD3<Float> {
            let i = y * sheet.bytesPerRow + x * 4
            return SIMD3(Float(bytes[i + 2]), Float(bytes[i + 1]), Float(bytes[i])) / 255
        }
        var surface: [SIMD4<Float>] = []
        surface.reserveCapacity(6 * side * side)
        for face in 0..<6 {
            for y in 0..<side {
                for x in 0..<side {
                    let (x, y) = (face % 3 * side + x, face / 3 * side + y)
                    surface.append(SIMD4(simd_normalize(pixel(x, y) * 2 - 1), pixel(x, y + side * 2).x * 1.25))
                }
            }
        }
        self.surface = surface
        dyes = tints.map { tint in
            let dye = SIMD3(Float(tint.b), Float(tint.g), Float(tint.r))
            let dark = SIMD3(pow(dye.x, 1.7), pow(dye.y, 1.7), pow(dye.z, 1.7)) * 0.3, pale = 1 - (1 - dye) * 0.42
            return (0..<Self.shades).map { i in
                let light = Float(i) / Float(Self.shades - 1) * 1.25
                let color = light < 0.62 ? simd_mix(dark, dye, SIMD3(repeating: light / 0.62))
                    : simd_mix(dye, pale, SIMD3(repeating: (light - 0.62) / 0.63))
                let c = simd_clamp(color, SIMD3(), SIMD3(repeating: 1)) * 255 + 0.5
                return 0xFF00_0000 | UInt32(c.z) << 16 | UInt32(c.y) << 8 | UInt32(c.x)
            }
        }
    }

    private func globe(_ n: Int) -> [SIMD4<Float>] {
        if let globe = globes[n] { return globe }
        let globe = (0..<n * n).map { i in
            let p = (SIMD2(Float(i % n), Float(i / n)) + 0.5) * (2 * Self.reach / Float(n)) - Self.reach
            let r = min(simd_length(p), 0.998), flat = simd_length(p) > r ? p * (r / simd_length(p)) : p
            let z = (1 - r * r).squareRoot()
            return SIMD4(flat.x, flat.y, z, 0.1 * pow(1 - z, 2.5))
        }
        globes[n] = globe
        return globe
    }

    /// `light` points from the ball to where the light comes from. `width` is how many pixels the ball covers.
    func ball(turn: simd_quatd, light: SIMD3<Float>, dye: Int, width: Double) -> CGImage? {
        // In steps, so that a cat of any size makes do with one globe.
        let n = min(max(Int((width * Double(Self.reach) / 16).rounded(.up)) * 16, Self.pixels.lowerBound), Self.pixels.upperBound)
        // Not worth it for less than half a pixel.
        if let last, last.light == light, last.dye == dye, last.size == n,
           acos(min(abs(simd_dot(last.turn, turn)), 1)) * width < 0.5 { return last.image }
        let globe = globe(n), side = Self.side, scale = Float(side) / 2, limit = Float(side) - 1.001
        // Everything is worked out in the frame of the ball, so that only the light has to turn.
        let back = simd_float3x3(simd_quatf(ix: Float(turn.imag.x), iy: Float(turn.imag.y), iz: Float(turn.imag.z), r: Float(turn.real))).transpose
        let sun = back * light, radius = Float(n) / 2 / Self.reach
        let image = Pictures.redraw(width: n, height: n) { context in
            guard let pixels = context.data?.bindMemory(to: UInt32.self, capacity: n * n) else { return }
            surface.withUnsafeBufferPointer { surface in
                globe.withUnsafeBufferPointer { globe in
                    dyes[dye].withUnsafeBufferPointer { dye in
                        for i in 0..<n * n {
                            let x = Float(i % n) + 0.5 - Float(n) / 2, y = Float(i / n) + 0.5 - Float(n) / 2
                            let r = (x * x + y * y).squareRoot() / radius
                            guard r < Self.reach else { continue }
                            let at = globe[i], out = SIMD3(at.x, at.y, at.z), d = back * out
                            // Which side of the cube, and where on it.
                            let a = abs(d)
                            let (face, u, v, far) = a.x >= a.y && a.x >= a.z ? (d.x > 0 ? 0 : 1, d.y, d.z, a.x)
                                : a.y >= a.z ? (d.y > 0 ? 2 : 3, d.x, d.z, a.y) : (d.z > 0 ? 4 : 5, d.x, d.y, a.z)
                            let px = min(max((u / far + 1) * scale - 0.5, 0), limit), py = min(max((v / far + 1) * scale - 0.5, 0), limit)
                            let ix = Int(px), iy = Int(py), fx = px - Float(ix), fy = py - Float(iy)
                            let spot = (face * side + iy) * side + ix
                            let wool = (surface[spot] * (1 - fx) + surface[spot + 1] * fx) * (1 - fy)
                                + (surface[spot + side] * (1 - fx) + surface[spot + side + 1] * fx) * fy
                            // Wool is soft: light creeps around it.
                            let facing = wool.x * sun.x + wool.y * sun.y + wool.z * sun.z
                            let lit = min(max(facing * 0.8 + 0.2, 0), 1) * min(max(simd_dot(out, light) * 0.75 + 0.42, 0), 1)
                            let shade = (0.3 + 0.74 * lit + at.w) * (0.3 + 0.86 * wool.w) / 0.92
                            let color = dye[min(max(Int(shade / 1.25 * Float(Self.shades - 1)), 0), Self.shades - 1)]
                            var cover = min((1 - r) * radius + 0.5, 1)
                            if cover < 1 {
                                // Hairs, each as long as chance has it.
                                let hash = UInt32(truncatingIfNeeded: spot) &* 2_654_435_761, length = Float((hash ^ hash >> 15) & 1023) / 1023
                                cover = max(cover, min(max((length * length * 0.1 - (r - 1)) / 0.02, 0), 1) * 0.4, 0)
                            }
                            pixels[i] = cover >= 1 ? color : Self.faded(color, cover)
                        }
                    }
                }
            }
        }
        last = image.map { (turn, light, dye, n, $0) }
        return image
    }

    private static func faded(_ color: UInt32, _ cover: Float) -> UInt32 {
        let k = UInt32(cover * 256)
        return (((color >> 8) & 0xFF00FF) * k) & 0xFF00_FF00 | (((color & 0xFF00FF) * k) >> 8) & 0xFF00FF
    }
}
