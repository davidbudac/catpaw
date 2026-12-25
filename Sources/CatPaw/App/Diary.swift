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
            case .tailPull: times("Had its tail pulled. Rude.", "tail pulls. Rude.")
            }
        }
    }
}
