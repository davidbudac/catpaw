import AppKit
import XCTest
@testable import CatPaw

final class HomecomingTests: XCTestCase {
    private let center = NotificationCenter()
    private var time = Date(timeIntervalSince1970: 0)
    private var isLocked = false
    private var hellos = 0
    private var home: Homecoming!

    override func setUp() {
        home = Homecoming(center: center, now: { [unowned self] in time }, isLocked: { [unowned self] in isLocked })
        home.onReturn = { [unowned self] in hellos += 1 }
        home.watch()
    }

    private func sleep(for seconds: TimeInterval) {
        center.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        time += seconds
        center.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
    }

    func testSaysHelloOnceAfterALongSleep() {
        sleep(for: 3600)
        XCTAssertEqual(hellos, 0, "nobody is there yet")
        home.noticeActivity()
        home.noticeActivity()
        XCTAssertEqual(hellos, 1)
    }

    func testIgnoresShortBreaksAndOrdinaryActivity() {
        home.noticeActivity()
        sleep(for: 60)
        home.noticeActivity()
        XCTAssertEqual(hellos, 0)
    }

    func testWaitsBehindTheLockScreen() {
        isLocked = true
        sleep(for: 3600)
        home.noticeActivity()
        XCTAssertEqual(hellos, 0)
        isLocked = false
        home.noticeActivity()
        XCTAssertEqual(hellos, 1)
    }

    /// Macs wake up briefly by themselves; the absence is still one long one.
    func testWakingWithNobodyThereDoesNotStartOver() {
        for _ in 0..<4 { sleep(for: 120) }
        home.noticeActivity()
        XCTAssertEqual(hellos, 1)
    }
}
