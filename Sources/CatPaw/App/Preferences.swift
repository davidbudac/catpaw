import Foundation

/// User settings, stored in `UserDefaults`. Any key can be overridden for one
/// launch from the command line, e.g. `swift run CatPaw -coat ginger -chance 1`.
enum Preferences {
    enum Key {
        static let coat = "coat"
        static let temperament = "temperament"
        static let hidingSpot = "hidingSpot"
        static let chance = "chance"
        static let size = "size"
        static let idle = "idle"
    }

    enum Default {
        static let coat = Coat.socks
        static let temperament = Temperament.feline
        static let hidingSpot = HidingSpot.automatic
        static let chance = 0.4
        static let size = 1.15
        static let idle = true
    }

    static let sizes = 0.7...1.8

    private static var store: UserDefaults { .standard }

    static func registerDefaults() {
        store.register(defaults: [
            Key.chance: Default.chance, Key.size: Default.size, Key.idle: Default.idle,
        ])
    }

    static var coat: Coat {
        get { store.string(forKey: Key.coat).flatMap(Coat.init) ?? Default.coat }
        set { store.set(newValue.rawValue, forKey: Key.coat) }
    }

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
}
