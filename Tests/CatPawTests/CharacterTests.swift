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
