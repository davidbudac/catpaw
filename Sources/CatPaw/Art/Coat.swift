import CoreGraphics

struct Tint: Equatable {
    var r, g, b: CGFloat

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

    func darkened(by amount: CGFloat) -> Tint {
        var tint = self
        tint.r *= 1 - amount
        tint.g *= 1 - amount
        tint.b *= 1 - amount
        return tint
    }

    var cgColor: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: 1) }
}

/// The cat's colouring: flat fills only.
enum Coat: String, CaseIterable, Identifiable {
    case socks, ginger, peach, tan, lilac, silver, tuxedo, snow, siamese, midnight

    struct Palette {
        var fur: Tint
        /// Tabby markings, if any.
        var stripe: Tint?
        var beans: Tint
        /// The colour of the paw when it differs from the arm.
        var mitten: Tint?
        /// The short creases between toes.
        var crease: Tint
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
        }
    }

    var palette: Palette {
        func coat(_ fur: UInt32, stripe: UInt32? = nil, beans: UInt32, mitten: UInt32? = nil,
                  crease: UInt32) -> Palette {
            Palette(fur: Tint(fur), stripe: stripe.map(Tint.init), beans: Tint(beans),
                    mitten: mitten.map(Tint.init), crease: Tint(crease))
        }
        return switch self {
        case .socks: coat(0x858585, stripe: 0x636363, beans: 0xFAC7CC, crease: 0x6B6B6B)
        case .ginger: coat(0xFF994D, stripe: 0xF76E29, beans: 0xFCC9CC, crease: 0xEB7A2E)
        case .peach: coat(0xFAC49C, stripe: 0xDB8A52, beans: 0xDB8A52, crease: 0xE5A373)
        case .tan: coat(0xDEA67D, stripe: 0xC97F4B, beans: 0xFAC7C9, crease: 0xC4875B)
        case .lilac: coat(0xC4B3B5, stripe: 0xA68A8F, beans: 0xFAC2C9, crease: 0xA99396)
        case .silver: coat(0xC7C7C7, stripe: 0xA3A3A3, beans: 0xFF969E, crease: 0xA9A9A9)
        case .tuxedo: coat(0x33333A, beans: 0xF7A8B4, mitten: 0xF7F4EF, crease: 0xD3CCC4)
        case .snow: coat(0xF8F5F0, beans: 0xF7A8B4, crease: 0xD8D1C8)
        case .siamese: coat(0xEFE0CB, beans: 0xC98F8C, mitten: 0x6B4F43, crease: 0x523A30)
        case .midnight: coat(0x36363F, beans: 0x6E6470, crease: 0x25252C)
        }
    }
}
