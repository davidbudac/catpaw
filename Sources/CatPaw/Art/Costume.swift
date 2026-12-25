import Foundation

/// What the cat puts up with a few times a year. Chosen when it comes out, and
/// passed along; nothing that draws looks at the calendar.
enum Costume: String, CaseIterable {
    case santa, witch, party

    static func worn(on date: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> Costume? {
        switch (calendar.component(.month, from: date), calendar.component(.day, from: date)) {
        case (12, 31), (1, 1): .party
        case (12, _): .santa
        case (10, 24...31): .witch
        default: nil
        }
    }
}
