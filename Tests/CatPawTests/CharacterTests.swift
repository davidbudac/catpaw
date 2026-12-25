import XCTest
@testable import CatPaw

final class CharacterTests: XCTestCase {
    func testCostumesFollowTheCalendar() {
        let calendar = Calendar(identifier: .gregorian)
        func worn(_ month: Int, _ day: Int) -> Costume? {
            .worn(on: calendar.date(from: DateComponents(year: 2026, month: month, day: day))!, calendar: calendar)
        }
        XCTAssertEqual(worn(12, 25), .santa)
        XCTAssertEqual(worn(12, 31), .party)
        XCTAssertEqual(worn(1, 1), .party)
        XCTAssertNil(worn(1, 2))
        XCTAssertEqual(worn(10, 31), .witch)
        XCTAssertNil(worn(6, 15))
    }

    func testItHasABirthday() {
        let calendar = Calendar(identifier: .gregorian)
        func day(_ year: Int, _ month: Int, _ day: Int) -> Date { calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 15))! }
        let movedIn = day(2026, 6, 15)
        XCTAssertNil(Costume.worn(on: movedIn, movedIn: movedIn, calendar: calendar))
        XCTAssertEqual(Costume.worn(on: day(2027, 6, 15), movedIn: movedIn, calendar: calendar), .party)
        XCTAssertNil(Costume.worn(on: day(2027, 6, 16), movedIn: movedIn, calendar: calendar))
        XCTAssertEqual(Costume.worn(on: day(2027, 12, 25), movedIn: day(2026, 12, 25), calendar: calendar), .party)
    }

    func testItYawnsAtNight() {
        for hour in [23, 0, 4] { XCTAssertEqual(Act.face(.curious).at(hour: hour), .face(.sleepy)) }
        for hour in [5, 12, 22] { XCTAssertEqual(Act.face(.curious).at(hour: hour), .face(.curious)) }
        XCTAssertEqual(Act.move(.boop).at(hour: 2), .move(.boop))
    }

    func testGiftsComeInTime() {
        let store = UserDefaults(suiteName: "CatPawGiftTests")!
        store.removePersistentDomain(forName: "CatPawGiftTests")
        defer { store.removePersistentDomain(forName: "CatPawGiftTests") }
        let diary = Diary(store: store), start = Date(timeIntervalSince1970: 0)
        func hours(_ n: Double) -> Date { start.addingTimeInterval(n * 3600) }
        XCTAssertFalse(diary.isGiftDue(on: hours(100)), "it has only just met you")
        diary.moveIn(on: start)
        XCTAssertFalse(diary.isGiftDue(on: hours(3.9)))
        XCTAssertTrue(diary.isGiftDue(on: hours(4)))
        diary.offered(on: hours(4))
        XCTAssertFalse(diary.isGiftDue(on: hours(7.9)))
        for _ in 0..<12 { diary.record(.petted) }
        XCTAssertTrue(diary.isGiftDue(on: hours(7)), "petting helps")
        for _ in 0..<500 { diary.record(.treat) }
        XCTAssertFalse(diary.isGiftDue(on: hours(4.9)), "but there is a limit")
        for _ in 0..<500 { diary.record(.tailPull) }
        XCTAssertEqual(diary.timeBetweenGifts, 4 * 3600, "it doesn't hold a grudge")

        // Nothing twice before everything once.
        var rng = SeededGenerator(seed: 5)
        for _ in Gift.allCases { diary.keep(diary.nextGift(using: &rng)) }
        XCTAssertEqual(Gift.allCases.map(diary.count), Gift.allCases.map { _ in 1 })
        _ = diary.nextGift(using: &rng)
    }

    func testDiaryRemembers() {
        let store = UserDefaults(suiteName: "CatPawTests")!
        store.removePersistentDomain(forName: "CatPawTests")
        defer { store.removePersistentDomain(forName: "CatPawTests") }
        let diary = Diary(store: store)
        XCTAssertEqual(diary.lines, [])
        diary.moveIn(on: Date(timeIntervalSince1970: 0))
        diary.moveIn(on: Date())
        XCTAssertEqual(diary.movedIn, Date(timeIntervalSince1970: 0))
        diary.record(.highFive)
        diary.record(.highFive)
        diary.record(.treat)
        XCTAssertEqual(diary.lines.dropFirst(), ["2 high fives", "Ate a fish"])
    }

    func testReactionsMixFacesAndTailsIn() {
        for isCalm in [false, true] {
            var rng = SeededGenerator(seed: 3)
            var last: Act?
            var counts: [Act: Int] = [:]
            for _ in 0..<2000 {
                let act = Act.reaction(after: last, from: isCalm ? Move.calm : Move.allCases, isCalm: isCalm, using: &rng)
                XCTAssertNotEqual(act, last)
                counts[act, default: 0] += 1
                last = act
            }
            XCTAssert((150...450).contains(counts[.face(.curious)] ?? 0))
            XCTAssertEqual(counts[.tail] == nil, isCalm, "a swishing tail is too much with Reduce Motion on")
            XCTAssertNil(counts[.treat])
            XCTAssertNil(counts[.laser])
        }
    }

    func testEveryActHasAWorkingName() {
        for name in Act.names { XCTAssertNotNil(Act(name: name), name) }
        XCTAssertNil(Act(name: "bark"))
    }

    func testActionsHaveConsequences() {
        XCTAssertEqual(Act.sequel(to: .treat), .face(.happy))
        XCTAssertEqual(Act.sequel(to: .tailPull), .face(.grumpy))
        XCTAssertNil(Act.sequel(to: .petted))
    }
}
