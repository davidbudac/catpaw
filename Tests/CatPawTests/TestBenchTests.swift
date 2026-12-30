import XCTest
@testable import CatPaw

final class TestBenchTests: XCTestCase {
    override func tearDown() { Preferences.pretend([:]) }

    func testPretendingChangesSettingsWithoutSavingThem() {
        let coat = Preferences.coat, size = Preferences.size, chance = Preferences.chance
        let saved = UserDefaults.standard.persistentDomain(forName: ProcessInfo.processInfo.processName)?[Preferences.Key.coat] as? String

        var choices = TestBench.Choices()
        choices.coat = .tiger
        choices.size = 1.8
        choices.alwaysReacts = true
        Preferences.pretend(choices.preferences)
        XCTAssertEqual(Preferences.coat, .tiger)
        XCTAssertEqual(Preferences.size, 1.8)
        XCTAssertEqual(Preferences.chance, 1)

        choices.coat = nil
        Preferences.pretend(choices.preferences)
        XCTAssertEqual(Preferences.coat, coat, "one choice taken back")
        XCTAssertEqual(Preferences.size, 1.8)

        Preferences.pretend([:])
        XCTAssertEqual(Preferences.size, size)
        XCTAssertEqual(Preferences.chance, chance)
        XCTAssertEqual(UserDefaults.standard.persistentDomain(forName: ProcessInfo.processInfo.processName)?[Preferences.Key.coat] as? String, saved)
    }

    func testEverythingInTheMenuIsOnThePanel() {
        let faces = TestBench.faces.map(\.act)
        XCTAssertEqual(Set(Act.tricks).subtracting(TestBench.tricks + faces), [])
        let titles = (TestBench.tricks + faces + Act.toys + Gift.allCases.flatMap { [.gift($0), .theft($0)] }).map(TestBench.title)
        XCTAssertEqual(Set(titles).count, titles.count)
    }

    func testComesFromTheEdgeItIsTold() {
        let screens = [Display(frame: CGRect(x: 0, y: 0, width: 1512, height: 982)),
                       Display(frame: CGRect(x: 1512, y: 0, width: 1920, height: 1080))]
        for edge in Edge.allCases {
            let perch = Perch.on(edge, near: CGPoint(x: 1600, y: 500), displays: screens, scale: 1)!
            XCTAssertEqual(perch.edge, edge)
            XCTAssertEqual(perch.display, screens[1].frame)
        }
    }
}
