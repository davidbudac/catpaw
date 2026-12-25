import Foundation

/// What the cat puts up with a few times a year. Chosen when it comes out, and
/// passed along; nothing that draws looks at the calendar.
enum Costume: String, CaseIterable {
    case santa, witch, party

    static func worn(on date: Date, movedIn: Date? = nil, calendar: Calendar = Calendar(identifier: .gregorian)) -> Costume? {
        if let movedIn, isAnniversary(date, of: movedIn, calendar) { return .party }
        return switch (calendar.component(.month, from: date), calendar.component(.day, from: date)) {
        case (12, 31), (1, 1): .party
        case (12, _): .santa
        case (10, 24...31): .witch
        default: nil
        }
    }

    /// The day it moved in counts as its birthday, from the first year on.
    private static func isAnniversary(_ date: Date, of start: Date, _ calendar: Calendar) -> Bool {
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        let first = calendar.dateComponents([.year, .month, .day], from: start)
        return day.month == first.month && day.day == first.day && day.year! > first.year!
    }
}
