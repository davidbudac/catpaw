import Foundation

/// User settings, stored in `UserDefaults`. Any key can be overridden for one
/// launch from the command line, e.g. `swift run CatPaw -coat ginger -chance 1`.
enum Preferences {
    enum Key {
        static let coat = "coat"
        static let pawStyle = "pawStyle"
        static let temperament = "temperament"
        static let hidingSpot = "hidingSpot"
        static let chance = "chance"
        static let size = "size"
        static let idle = "idle"
        static let name = "name"
        static let costumes = "costumes"
        static let purr = "purr"
        static let design = "design"
        static let colorway = "colorway"
    }

    enum Default {
        static let coat = Coat.socks
        static let temperament = Temperament.feline
        static let hidingSpot = HidingSpot.automatic
        static let chance = 0.4
        static let size = 1.15
        static let idle = true
        static let costumes = true
        static let purr = true
    }

    static let sizes = 0.7...1.8

    private static var store: UserDefaults { .standard }

    static func registerDefaults() {
        store.register(defaults: [
            Key.chance: Default.chance, Key.size: Default.size, Key.idle: Default.idle,
            Key.costumes: Default.costumes, Key.purr: Default.purr,
        ])
    }

    static var coat: Coat {
        get { store.string(forKey: Key.coat).flatMap(Coat.init) ?? Default.coat }
        set { store.set(newValue.rawValue, forKey: Key.coat) }
    }

    /// What the cat is made of, or `nil` if it is simply drawn, in one of the coats.
    static var design: Design? {
        get { store.string(forKey: Key.design).flatMap(Design.Kind.init).map { Design(kind: $0, colorway: store.integer(forKey: Key.colorway)) } }
        set {
            store.set(newValue?.kind.rawValue, forKey: Key.design)
            newValue?.prepare()
        }
    }

    /// The paw the cat always has, or `nil` for a different one each visit.
    static var pawStyle: PawStyle? { store.string(forKey: Key.pawStyle).flatMap(PawStyle.init) }

    static var temperament: Temperament {
        store.string(forKey: Key.temperament).flatMap(Temperament.init) ?? Default.temperament
    }

    static var hidingSpot: HidingSpot {
        store.string(forKey: Key.hidingSpot).flatMap(HidingSpot.init) ?? Default.hidingSpot
    }

    /// Probability of reacting to a double-click.
    static var chance: Double { min(max(store.double(forKey: Key.chance), 0), 1) }

    static var size: Double { min(max(store.double(forKey: Key.size), sizes.lowerBound), sizes.upperBound) }

    static var idle: Bool { store.bool(forKey: Key.idle) }

    /// What the cat is called, if it has been given a name.
    static var name: String? {
        let name = store.string(forKey: Key.name)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? nil : name
    }

    /// Whether it dresses up for the holidays.
    static var costumes: Bool { store.bool(forKey: Key.costumes) }

    /// Whether petting can be felt through the trackpad.
    static var purr: Bool { store.bool(forKey: Key.purr) }
}
