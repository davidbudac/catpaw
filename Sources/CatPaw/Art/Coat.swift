import CoreGraphics

struct Tint: Equatable {
    var r, g, b: CGFloat
    /// Less than 1 lets what is underneath show through: shadows and light.
    var a: CGFloat = 1

    init(_ hex: UInt32) {
        r = CGFloat(hex >> 16 & 0xFF) / 255
        g = CGFloat(hex >> 8 & 0xFF) / 255
        b = CGFloat(hex & 0xFF) / 255
    }

    func lightened(by amount: CGFloat) -> Tint {
        var tint = self
        tint.r += (1 - r) * amount
        tint.g += (1 - g) * amount
        tint.b += (1 - b) * amount
        return tint
    }

    func mixed(with other: Tint, _ amount: CGFloat) -> Tint {
        var tint = self
        tint.r += (other.r - r) * amount
        tint.g += (other.g - g) * amount
        tint.b += (other.b - b) * amount
        return tint
    }

    func faded(to alpha: CGFloat) -> Tint {
        var tint = self
        tint.a = alpha
        return tint
    }

    var isDark: Bool { 0.3 * r + 0.59 * g + 0.11 * b < 0.45 }

    func darkened(by amount: CGFloat) -> Tint {
        var tint = self
        tint.r *= 1 - amount
        tint.g *= 1 - amount
        tint.b *= 1 - amount
        return tint
    }

    var cgColor: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
}

/// The cat's colouring. Outlines, shadows and light are made from these; see `Sketch`.
enum Coat: String, CaseIterable, Identifiable {
    case socks, ginger, peach, tan, lilac, silver, tuxedo, snow, siamese, midnight, marmalade, calico
    /// Not a cat you can choose.
    case tiger

    /// The ones to pick from.
    static let choices = allCases.filter { $0 != .tiger }

    /// How often something else entirely lives behind the edge.
    static let tigerChance = 0.02

    /// What comes out this time: nearly always the cat you chose. A tiger is
    /// far too much with Reduce Motion on.
    static func next(for chosen: Coat, isCalm: Bool, using rng: inout some RandomNumberGenerator) -> Coat {
        !isCalm && Double.random(in: 0..<1, using: &rng) < tigerChance ? .tiger : chosen
    }

    /// How big the animal is, next to the cat.
    var size: Double { self == .tiger ? TigerArtist.size : 1 }

    struct Palette {
        var fur: Tint
        /// Tabby markings, if any.
        var stripe: Tint?
        var beans: Tint
        /// The colour of the paw when it differs from the arm.
        var mitten: Tint?
        /// The short creases between toes.
        var crease: Tint
        var eyes: Tint
        /// Two colours of blotches, for a calico.
        var patches: (warm: Tint, dark: Tint)?
        var innerEar: Tint
        var nose: Tint
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .socks: "Charcoal"
        case .ginger: "Ginger"
        case .peach: "Peach"
        case .tan: "Tan"
        case .lilac: "Lilac"
        case .silver: "Silver"
        case .tuxedo: "Tuxedo"
        case .snow: "Snow"
        case .siamese: "Siamese"
        case .midnight: "Midnight"
        case .marmalade: "Marmalade"
        case .calico: "Calico"
        case .tiger: "Tiger"
        }
    }

    var palette: Palette {
        func coat(_ fur: UInt32, stripe: UInt32? = nil, beans: UInt32, mitten: UInt32? = nil,
                  crease: UInt32, eyes: UInt32,
                  patches: (warm: UInt32, dark: UInt32)? = nil, innerEar: UInt32? = nil, nose: UInt32 = 0xEE7F94) -> Palette {
            // Pink, with a little of the fur in it.
            let ear = Tint(fur).mixed(with: Tint(0xF58FA3), 0.12).mixed(with: Tint(0xFFB9C4), 0.85)
            return Palette(fur: Tint(fur), stripe: stripe.map(Tint.init), beans: Tint(beans),
                           mitten: mitten.map(Tint.init), crease: Tint(crease), eyes: Tint(eyes),
                           patches: patches.map { (Tint($0.warm), Tint($0.dark)) },
                           innerEar: innerEar.map(Tint.init) ?? ear, nose: Tint(nose))
        }
        return switch self {
        case .socks: coat(0x858585, stripe: 0x636363, beans: 0xFAC7CC, crease: 0x6B6B6B, eyes: 0xB9D36A)
        case .ginger: coat(0xFF994D, stripe: 0xF76E29, beans: 0xFCC9CC, crease: 0xEB7A2E, eyes: 0x7FB069)
        case .peach: coat(0xFAC49C, stripe: 0xDB8A52, beans: 0xDB8A52, crease: 0xE5A373, eyes: 0x6FB3B8)
        case .tan: coat(0xDEA67D, stripe: 0xC97F4B, beans: 0xFAC7C9, crease: 0xC4875B, eyes: 0xE3B341)
        case .lilac: coat(0xC4B3B5, stripe: 0xA68A8F, beans: 0xFAC2C9, crease: 0xA99396, eyes: 0xE0A84E)
        case .silver: coat(0xC7C7C7, stripe: 0xA3A3A3, beans: 0xFF969E, crease: 0xA9A9A9, eyes: 0x8CC084)
        case .tuxedo: coat(0x33333A, beans: 0xF7A8B4, mitten: 0xF7F4EF, crease: 0xD3CCC4, eyes: 0xF2C94C)
        case .snow: coat(0xF8F5F0, beans: 0xF7A8B4, crease: 0xD8D1C8, eyes: 0x6CB4E4)
        case .siamese: coat(0xEFE0CB, beans: 0xC98F8C, mitten: 0x6B4F43, crease: 0x523A30, eyes: 0x5AA9E6, innerEar: 0xD9A19C)
        case .midnight: coat(0x36363F, beans: 0x6E6470, crease: 0x25252C, eyes: 0xF4C542, innerEar: 0x8A6B7C, nose: 0xB07F90)
        case .marmalade: coat(0xFF9F52, stripe: 0xF27A2B, beans: 0xF7A8B4, mitten: 0xFBF5EC, crease: 0xDCD0C2, eyes: 0x8DBF5A)
        case .calico: coat(0xFAF4EA, beans: 0xF7A8B4, crease: 0xD9CFC3, eyes: 0x9CC36B, patches: (warm: 0xF29A4C, dark: 0x4A4048))
        case .tiger: coat(0xE8731C, stripe: 0x1E1719, beans: 0x4A3538, crease: 0x9C4710, eyes: 0xF5C22E, nose: 0xB5535A)
        }
    }
}
