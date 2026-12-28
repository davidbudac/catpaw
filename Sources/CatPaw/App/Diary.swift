import Foundation

/// What the cat remembers. Kept on this Mac, like the settings.
struct Diary {
    var store = UserDefaults.standard

    private func key(_ happening: Happening) -> String { "diary." + happening.rawValue }
    private static let movedInKey = "diary.movedIn"

    func count(_ happening: Happening) -> Int { store.integer(forKey: key(happening)) }

    func record(_ happening: Happening) { store.set(count(happening) + 1, forKey: key(happening)) }

    /// The day the cat first wrote in its diary.
    var movedIn: Date? { store.object(forKey: Self.movedInKey) as? Date }

    func moveIn(on date: Date = Date()) {
        if movedIn == nil { store.set(date, forKey: Self.movedInKey) }
    }

    // MARK: Gifts

    private static let lastGiftKey = "diary.lastGift"
    private func key(_ gift: Gift) -> String { "diary.gift." + gift.rawValue }

    /// How many of these you have kept.
    func count(_ gift: Gift) -> Int { store.integer(forKey: key(gift)) }

    func keep(_ gift: Gift) { store.set(count(gift) + 1, forKey: key(gift)) }

    /// Everything you have kept. What the cat steals it only borrows, so this
    /// never shrinks.
    var keepsakes: [Gift] { Gift.allCases.filter { count($0) > 0 } }

    /// Whether you took it or not, it was a lot of work to find.
    func offered(on date: Date = Date()) { store.set(date, forKey: Self.lastGiftKey) }

    /// The fonder it is of you, the sooner it finds you something: after four
    /// hours at first, and eventually after one.
    var timeBetweenGifts: TimeInterval {
        let fondness = [.petted, .highFive, .treat, .yarn].reduce(0) { $0 + count($1) } - 2 * count(.tailPull)
        return max(4 * 60 - 5 * Double(max(fondness, 0)), 60) * 60
    }

    func isGiftDue(on date: Date = Date()) -> Bool {
        guard let last = store.object(forKey: Self.lastGiftKey) as? Date ?? movedIn else { return false }
        return date.timeIntervalSince(last) >= timeBetweenGifts
    }

    /// Something you don't have yet, while there is such a thing.
    func nextGift(using rng: inout some RandomNumberGenerator) -> Gift {
        let new = Gift.allCases.filter { count($0) == 0 }
        return (new.isEmpty ? Gift.allCases : new).randomElement(using: &rng)!
    }

    // MARK: Reading it

    /// One line per kind of memory it has.
    var lines: [String] {
        let since = movedIn.map { ["Moved in on \($0.formatted(date: .long, time: .omitted))"] } ?? []
        return since + Happening.allCases.compactMap { happening in
            let n = count(happening)
            guard n > 0 else { return nil }
            func times(_ one: String, _ many: String) -> String { n == 1 ? one : "\(n) \(many)" }
            return switch happening {
            case .petted: n == 1 ? "Was petted once" : "Was petted \(n) times"
            case .highFive: times("Gave a high five", "high fives")
            case .noseBoop: times("Had its nose booped", "nose boops")
            case .treat: times("Ate a fish", "fish eaten")
            case .yarn: times("Played with a ball of yarn", "balls of yarn played with")
            case .gift: n == 1 ? "Brought you a gift" : "Brought you \(n) gifts"
            case .theft: n == 1 ? "Borrowed one of your gifts" : "Borrowed your gifts \(n) times"
            case .rescue: n == 1 ? "Was caught stealing" : "Was caught stealing \(n) times"
            case .snatch: n == 1 ? "Caught the cursor" : "Caught the cursor \(n) times"
            case .tailPull: times("Had its tail pulled. Rude.", "tail pulls. Rude.")
            }
        }
    }
}
