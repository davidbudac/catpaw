import CoreText
import SwiftUI
import XCTest
@testable import CatPaw

/// The panel, its windows, and the cat that lives in them.
final class HomeTests: XCTestCase {
    override func tearDown() { Preferences.pretend([:]) }

    // MARK: Living there

    private let away = CGPoint(x: 0, y: -400)

    private func resident(asleep: Bool = false) -> FacePlayer {
        var rng = SeededGenerator(seed: 7)
        var player = FacePlayer(.curious, edge: .bottom, temperament: .feline, using: &rng)
        player.stay(asleep: asleep)
        pass(3, player: &player)
        return player
    }

    private func pass(_ seconds: Double, cursor: CGPoint? = nil, player: inout FacePlayer) {
        let end = player.time + seconds
        while player.time < end { player.advance(1.0 / 60, cursor: cursor ?? away) }
    }

    private func on(_ player: FacePlayer, _ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y).applying(player.headTransform) }

    private func isUp(_ player: FacePlayer) -> Bool { !player.hasLeft && player.pose.depth > FacePlayer.depth(.full, .bottom) - 15 }

    func testAtHomeItNeverLeaves() {
        for asleep in [false, true] {
            var player = resident(asleep: asleep)
            for _ in 0..<60 {
                pass(1, player: &player)
                XCTAssertTrue(isUp(player), "after \(player.time) s")
                if asleep { XCTAssertLessThan(player.pose.open, 0.05) }
            }
        }
    }

    func testPettedAtHomeItPurrsAndGoesBackToWhatItWasDoing() {
        for asleep in [false, true] {
            var player = resident(asleep: asleep)
            let end = player.time + 4
            while player.time < end { player.advance(1.0 / 60, cursor: on(player, 24 * sin(player.time * 13), -10)) }
            XCTAssertTrue(player.isPurring)
            XCTAssertEqual(player.collectHappenings(), [.petted])
            pass(8, player: &player)
            XCTAssertFalse(player.isPurring)
            XCTAssertTrue(isUp(player))
            if asleep { XCTAssertLessThan(player.pose.open, 0.05) }
        }
    }

    func testBoopedTooOftenItDucksAndComesBack() {
        var player = resident()
        for _ in 0..<2 {
            player.poke(at: on(player, 0, 22))
            pass(0.8, player: &player)
        }
        XCTAssertEqual(player.collectHappenings(), [.noseBoop, .noseBoop])
        XCTAssertTrue(isUp(player))
        player.poke(at: on(player, 0, 22))
        pass(0.9, player: &player)
        XCTAssertFalse(isUp(player), "the third is one too many")
        XCTAssertFalse(player.hasLeft)
        pass(5, player: &player)
        XCTAssertTrue(isUp(player), "but it does live here")
        player.poke(at: on(player, 0, 22))
        XCTAssertEqual(player.collectHappenings(), [.noseBoop], "and it doesn't bear a grudge")
    }

    func testItLeavesWhenItIsWantedElsewhereAndReturns() {
        var player = resident()
        player.leave()
        pass(2, player: &player)
        XCTAssertTrue(player.hasLeft)
        player.stay()
        pass(3, player: &player)
        XCTAssertTrue(isUp(player))
    }

    func testItIsNotHomeIfItNeverWas() {
        var rng = SeededGenerator(seed: 7)
        var player = FacePlayer(.curious, edge: .bottom, temperament: .feline, using: &rng)
        player.leave()
        XCTAssertTrue(player.isFinished)
    }

    @MainActor func testThePanelKnowsWhenItIsAsleep() throws {
        let cat = Cat(), home = Home(cat, Updater())
        XCTAssertFalse(home.isNapping)
        XCTAssertFalse(home.isOpen)
        cat.toggleNap()
        XCTAssertEqual(try XCTUnwrap(home.napEnds).timeIntervalSinceNow, 60 * 60, accuracy: 5)
        cat.toggleNap()
        XCTAssertFalse(home.isNapping)
    }

    // MARK: The panel

    func testEveryTrickIsInThePanelOnce() {
        let shown = PanelView.tricks.flatMap(\.acts)
        XCTAssertEqual(shown.count, Act.tricks.count)
        XCTAssertEqual(Set(shown), Set(Act.tricks))
        XCTAssertEqual(PanelView.toys.map(\.act), Act.toys)
    }

    @MainActor func testThePanelHangsFromItsIconAndStaysOnTheScreen() {
        let screen = CGRect(x: 1512, y: 100, width: 1440, height: 875)
        func card(_ icon: CGRect?) -> CGRect {
            let frame = PawPanel.frame(under: icon, on: screen), margin = PawPanel.margin
            return CGRect(x: frame.minX + margin.left, y: frame.minY + margin.bottom, width: frame.width - margin.left - margin.right,
                          height: frame.height - margin.top - margin.bottom)
        }
        func icon(_ x: CGFloat) -> CGRect { CGRect(x: x, y: 975, width: 30, height: 25) }
        XCTAssertEqual(card(icon(2200)).midX, 2215)
        XCTAssertEqual(card(icon(2200)).maxY, 967, "just below the menu bar")
        XCTAssertEqual(card(icon(2920)).maxX, screen.maxX - 8, "not over the edge")
        XCTAssertEqual(card(icon(1500)).minX, screen.minX + 8)
        XCTAssertEqual(card(nil).midX, screen.midX, "no icon to be seen")
        XCTAssertLessThan(card(nil).maxY, screen.maxY)
        XCTAssertEqual(card(nil).width, PawPanel.width)
    }

    @MainActor func testAClickOnAnotherDisplayTellsWhereTheIconIs() {
        let screen = CGRect(x: 1512, y: 334, width: 3840, height: 1620), stale = CGRect(x: 933, y: 949, width: 38, height: 30)
        let click = CGPoint(x: 4724, y: 1939)
        XCTAssertEqual(PawPanel.icon(at: click, like: stale, on: screen, below: 1924), CGRect(x: 4705, y: 1924, width: 38, height: 30))
        XCTAssertEqual(PawPanel.icon(at: click, like: stale, on: screen, below: 1954).minY, 1924, "with a menu bar that hides itself")
    }

    @MainActor func testPaperWindowsCloseLikeAnyOther() {
        let window = PaperWindow("Test", Color.clear.frame(width: 10, height: 10))
        var closed = 0
        window.onClose = { closed += 1 }
        XCTAssertTrue(window.validateMenuItem(NSMenuItem(title: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")))
        window.performClose(nil)
        window.performClose(nil)
        XCTAssertEqual(closed, 1, "nobody is told twice")
    }

    func testTheSkyFollowsTheClock() {
        XCTAssertEqual([4, 5, 9, 10, 13, 14, 16, 17, 20, 21, 0].map(Sky.init(hour:)),
                       [.night, .morning, .morning, .noon, .noon, .tea, .tea, .dusk, .dusk, .night, .night])
    }

    // MARK: Lettering

    func testTheTypefacesComeWithTheApp() {
        XCTAssertEqual(CTFontCopyPostScriptName(Lettering.font(13)) as String, "ZenMaruGothic-Medium")
        XCTAssertEqual(CTFontCopyPostScriptName(Lettering.font(13, isBold: true)) as String, "ZenMaruGothic-Bold")
        XCTAssertEqual(CTFontCopyPostScriptName(Lettering.title(27, for: "Tommi")) as String, "BagelFatOne-Regular")
    }

    func testNamesWithCaronsCanBeWritten() {
        for name in ["Žofka", "Micka Š.", "Ňufík", "Łatek", "Мурка"] {
            let title = Lettering.title(27, for: name)
            XCTAssertNotEqual(CTFontCopyPostScriptName(title) as String, "BagelFatOne-Regular", name)
            for font in [title, Lettering.font(13), Lettering.font(13, isBold: true)] {
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: name + " ⌘", attributes: [.font: font]))
                for run in CTLineGetGlyphRuns(line) as! [CTRun] {
                    var glyphs = [CGGlyph](repeating: 0, count: CTRunGetGlyphCount(run))
                    CTRunGetGlyphs(run, CFRange(), &glyphs)
                    XCTAssertFalse(glyphs.contains(0), "\(name) has a hole in it")
                }
            }
        }
    }

    func testANameOfNothingIsNoName() {
        XCTAssertNil(Preferences.named("  \n"))
        XCTAssertEqual(Preferences.named(" Tommi "), "Tommi")
        Preferences.pretend([Preferences.Key.name: " "])
        XCTAssertNil(Preferences.name)
        XCTAssertEqual(DiaryView.title(Preferences.name), "Diary")
        XCTAssertEqual(DiaryView.title("Tommi"), "Tommi’s diary")
    }

    func testBadNewsCanComeWithSomethingToDo() {
        let notice = Notice(mood: .sheepish, title: "Oh no", text: "", no: "OK")
        XCTAssertNil(notice.yes)
        XCTAssertEqual(notice.offering("Fix it").yes, "Fix it")
        XCTAssertEqual(notice.offering("Fix it").no, "Later")
    }

    @MainActor func testAWindowOnlyBorrowsTheKeyboard() {
        let window = PaperWindow("Paper", Text("Hello"))
        XCTAssertTrue(window.canBecomeKey)
        XCTAssertTrue(window.styleMask.contains(.nonactivatingPanel), "an active app without windows would swallow what you type")
        XCTAssertFalse(window.hidesOnDeactivate)
    }
}
