import AppKit

/// Notices when you come back after the Mac, or just its screen, was asleep.
final class Homecoming {
    /// Shorter breaks don't call for a hello.
    static let longEnough: TimeInterval = 5 * 60

    /// Called as the screen wakes, whoever or whatever woke it.
    var onWake: () -> Void = {}
    /// Called once you are really there.
    var onReturn: () -> Void = {}

    private let now: () -> Date
    private let isLocked: () -> Bool
    private var awaySince: Date?
    private var mouse: Any?
    private var observers: [NSObjectProtocol] = []
    private let center: NotificationCenter

    init(center: NotificationCenter = NSWorkspace.shared.notificationCenter, now: @escaping () -> Date = Date.init,
         isLocked: @escaping () -> Bool = Homecoming.isScreenLocked) {
        self.center = center
        self.now = now
        self.isLocked = isLocked
    }

    deinit {
        observers.forEach(center.removeObserver)
        stopWaiting()
    }

    func watch() {
        func on(_ names: [Notification.Name], _ action: @escaping (Homecoming) -> Void) {
            observers += names.map {
                center.addObserver(forName: $0, object: nil, queue: nil) { [weak self] _ in self.map(action) }
            }
        }
        on([NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification]) { home in
            home.awaySince = home.awaySince ?? home.now()
        }
        on([NSWorkspace.screensDidWakeNotification, NSWorkspace.didWakeNotification]) { home in
            home.onWake()
            home.waitForSomeone()
        }
    }

    /// A Mac can wake by itself, and usually wakes to a lock screen. The first
    /// movement of the mouse after that means there is someone to wave at.
    private func waitForSomeone() {
        guard awaySince != nil, mouse == nil else { return }
        mouse = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .scrollWheel]) { [weak self] _ in
            self?.noticeActivity()
        }
    }

    func noticeActivity() {
        guard let since = awaySince, !isLocked() else { return }
        awaySince = nil
        stopWaiting()
        if now().timeIntervalSince(since) >= Self.longEnough { onReturn() }
    }

    private func stopWaiting() {
        mouse.map(NSEvent.removeMonitor)
        mouse = nil
    }

    private static func isScreenLocked() -> Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }
}
