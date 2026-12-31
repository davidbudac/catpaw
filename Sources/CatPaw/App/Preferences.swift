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
        static let snatches = "snatches"
        static let naps = "naps"
        static let sleepsIn = "sleepsIn"
        static let corner = "corner"
        static let cushion = "cushion"
        static let lastBedtime = "lastBedtime"
        static let updates = "updates"
        static let lastUpdateCheck = "lastUpdateCheck"
        static let updateFeed = "updateFeed"
        static let testing = "testing"
        static let adopting = "adopting"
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
        static let snatches = true
        static let naps = true
        static let sleepsIn = false
        static let corner = Corner.right
        static let cushion = false
        static let updates = true
        static let updateFeed = URL(string: "https://api.github.com/repos/davidbudac/catpaw/releases/latest")!
    }

    static let sizes = 0.7...1.8

    private static var store: UserDefaults { .standard }

    static func registerDefaults() {
        store.register(defaults: [
            Key.chance: Default.chance, Key.size: Default.size, Key.idle: Default.idle,
            Key.costumes: Default.costumes, Key.purr: Default.purr, Key.snatches: Default.snatches,
            Key.naps: Default.naps, Key.sleepsIn: Default.sleepsIn, Key.cushion: Default.cushion,
            Key.updates: Default.updates,
        ])
    }

    // MARK: Trying things out

    private static var launchArguments: [String: Any]?

    /// Puts these in front of the settings, the way the command line does.
    /// Nothing is saved, and an empty list puts everything back.
    static func pretend(_ values: [String: Any]) {
        let domain = UserDefaults.argumentDomain
        let arguments = launchArguments ?? store.volatileDomain(forName: domain)
        launchArguments = arguments
        store.removeVolatileDomain(forName: domain)
        store.setVolatileDomain(arguments.merging(values) { $1 }, forName: domain)
    }

    /// Whether the test panel opens at launch and keeps its button.
    static var testing: Bool { store.bool(forKey: Key.testing) }

    /// Whether to show the adoption certificate to someone who already has a cat.
    static var adopting: Bool { store.bool(forKey: Key.adopting) }

    // MARK: Settings

    static var coat: Coat {
        get { store.string(forKey: Key.coat).flatMap(Coat.init) ?? Default.coat }
        set { store.set(newValue.rawValue, forKey: Key.coat) }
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
        get { store.string(forKey: Key.name).flatMap(named) }
        set { store.set(newValue, forKey: Key.name) }
    }

    /// What someone typed, unless it was nothing.
    static func named(_ typed: String) -> String? {
        let name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    /// Whether it dresses up for the holidays.
    static var costumes: Bool { store.bool(forKey: Key.costumes) }

    /// Whether the cursor is fair game when it comes too close.
    static var snatches: Bool { store.bool(forKey: Key.snatches) }

    /// Whether it naps where you can see it, in a corner of the screen.
    static var naps: Bool { store.bool(forKey: Key.naps) }

    /// Whether it also sleeps there whenever it has nothing else to do.
    static var sleepsIn: Bool { store.bool(forKey: Key.sleepsIn) }

    static var corner: Corner { store.string(forKey: Key.corner).flatMap(Corner.init) ?? Default.corner }
    static var cushion: Bool { store.bool(forKey: Key.cushion) }

    /// When it last lay down there. The first time in a day it takes its time.
    static var lastBedtime: Date {
        get { store.object(forKey: Key.lastBedtime) as? Date ?? .distantPast }
        set { store.set(newValue, forKey: Key.lastBedtime) }
    }

    /// Whether petting can be felt through the trackpad.
    static var purr: Bool { store.bool(forKey: Key.purr) }

    /// Whether new releases install themselves.
    static var updates: Bool { store.bool(forKey: Key.updates) }

    static var lastUpdateCheck: Date {
        get { store.object(forKey: Key.lastUpdateCheck) as? Date ?? .distantPast }
        set { store.set(newValue, forKey: Key.lastUpdateCheck) }
    }

    /// Where releases are announced. Overridden only to try out an update.
    static var updateFeed: URL { store.string(forKey: Key.updateFeed).flatMap(URL.init) ?? Default.updateFeed }
}
