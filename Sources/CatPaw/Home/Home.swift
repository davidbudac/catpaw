import SwiftUI

/// Everything of the cat's that isn't the cat: the panel under the paw,
/// and its windows. Nothing of it exists until you open it.
@MainActor
final class Home: NSObject, ObservableObject {
    let cat: Cat
    private let updater: Updater
    private(set) lazy var bench = TestBench(cat)

    @Published private(set) var isOut = false
    /// Asleep in a corner of the screen.
    @Published private(set) var isInCorner = false
    /// When it wakes up, if it is asleep.
    @Published private(set) var napEnds: Date?
    /// The version that is waiting to be installed.
    @Published private(set) var news: String?
    @Published private(set) var isChecking = false

    enum Room { case settings, diary, certificate, notice }
    private var windows: [Room: PaperWindow] = [:]
    private var panel: PawPanel?
    private var closedPanel = Date.distantPast
    /// What the panel hangs from.
    private weak var icon: NSStatusBarButton?

    var isNapping: Bool { napEnds != nil }
    var canUpdate: Bool { UpdatePackage.isSupported }
    /// Whether anything is open that would be missed.
    var isOpen: Bool { panel != nil || !windows.isEmpty || bench.isOpen }

    init(_ cat: Cat, _ updater: Updater, icon: NSStatusBarButton? = nil) {
        self.cat = cat
        self.updater = updater
        self.icon = icon
        super.init()
        cat.onStir = { [weak self] in self?.look() }
        updater.onChange = { [weak self] in self?.look() }
        updater.tell = { [weak self] notice in await self?.tell(notice) ?? .no }
        look()
    }

    /// Sees what everyone is up to.
    private func look() {
        isOut = cat.isOut
        isInCorner = cat.isInCorner
        napEnds = cat.napEnds
        news = updater.available?.version.description
        isChecking = updater.isBusy
    }

    /// "5 of 8 gifts"
    var collection: String {
        let n = Diary().keepsakes.count
        return n == 0 ? "No gifts yet" : "\(n) of \(Gift.allCases.count) gifts"
    }

    // MARK: The panel

    /// The paw in the menu bar was clicked.
    func knock() {
        if windows[.certificate] != nil { return bring(.certificate) }
        // The click that closed it was this one.
        if panel != nil || Date().timeIntervalSince(closedPanel) < 0.3 { return closePanel() }
        guard let window = icon?.window, var screen = window.screen ?? NSScreen.main else { return openPanel() }
        var spot = window.frame
        // On a display you weren't using, the icon takes a moment to know where it is. The click knows.
        let mouse = NSEvent.mouseLocation, isClick = [.leftMouseDown, .rightMouseDown].contains(NSApp.currentEvent?.type)
        if isClick, !spot.contains(mouse), let other = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) {
            screen = other
            spot = PawPanel.icon(at: mouse, like: spot, on: other.frame, below: other.visibleFrame.maxY)
        }
        openPanel(under: spot, on: screen)
        light()
    }

    /// Keeps the paw lit while the panel hangs from it. It lets go of that along with the mouse button.
    private func light() {
        guard panel != nil else { return }
        icon?.highlight(true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self else { return }
            if NSEvent.pressedMouseButtons != 0 { light() } else if panel != nil { icon?.highlight(true) }
        }
    }

    /// Without an icon to hang from, in the middle of the screen.
    func openPanel(under icon: CGRect? = nil, on screen: NSScreen? = nil) {
        if windows[.certificate] != nil { return bring(.certificate) }
        guard panel == nil else { return }
        look()
        let mouse = NSEvent.mouseLocation
        guard let screen = screen ?? NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let showsBench = bench.isOpen || Preferences.testing || NSEvent.modifierFlags.contains(.option)
        let panel = PawPanel(PanelView(home: self, showsBench: showsBench))
        panel.onDismiss = { [weak self] in self?.closePanel() }
        self.panel = panel
        panel.open(under: icon, on: screen)
    }

    func closePanel() {
        guard let panel else { return }
        self.panel = nil
        closedPanel = Date()
        panel.close()
        icon?.highlight(false)
    }

    // MARK: Asking the cat

    /// `nil` leaves it to the cat. The panel makes way first: the cat goes for the cursor, and that is on it.
    func ask(for act: Act?) {
        closePanel()
        cat.perform(act)
    }

    /// The panel stays, so that you can see the lights go out.
    func toggleNap() {
        guard cat.isNapping else { return cat.toggleNap() }
        closePanel()
        cat.wakeUp()
    }

    func toggleBench() {
        closePanel()
        bench.isOpen ? bench.close() : bench.open()
    }

    func checkForUpdates() {
        closePanel()
        updater.checkNow()
    }

    // MARK: Windows

    func openSettings(naming: Bool = false) {
        open(.settings) { PaperWindow("CatPaw Settings", SettingsView(home: self, isNaming: naming)) }
    }

    func openDiary() {
        open(.diary) { PaperWindow(DiaryView.title(Preferences.name), DiaryView(home: self)) }
    }

    /// Calls `done` when it is signed, or put away unsigned: the cat moves in either way.
    func openCertificate(_ done: @escaping (_ isAdopted: Bool) -> Void) {
        var isAdopted = false
        open(.certificate) {
            let view = CertificateView(look: cat.look, isCalm: cat.isCalm, adopt: { [weak self] coat, name in
                guard let self, windows[.certificate] != nil else { return }
                Preferences.coat = coat
                Preferences.name = name
                isAdopted = true
                close(.certificate)
            }, coat: Preferences.coat, name: Preferences.name ?? "")
            return PaperWindow("Certificate of adoption", view)
        }
        whenClosed(.certificate) { done(isAdopted) }
    }

    private func tell(_ notice: Notice) async -> Notice.Answer {
        await withCheckedContinuation { continuation in
            var answer = Notice.Answer.no
            open(.notice) {
                let view = NoticeView(notice: notice, look: cat.look, isCalm: cat.isCalm) { [weak self] in
                    answer = $0
                    self?.close(.notice)
                }
                let window = PaperWindow(notice.title, hasShadow: false, view)
                window.level = .floating
                return window
            }
            whenClosed(.notice) { continuation.resume(returning: answer) }
        }
    }

    func close(_ room: Room) { windows[room]?.close() }

    private func open(_ room: Room, _ make: () -> PaperWindow) {
        closePanel()
        if windows[room] == nil {
            windows[room] = make()
            whenClosed(room) {}
        }
        bring(room)
    }

    private func whenClosed(_ room: Room, _ done: @escaping () -> Void) {
        windows[room]?.onClose = { [weak self] in
            self?.windows[room] = nil
            done()
        }
    }

    private func bring(_ room: Room) {
        windows[room]?.orderFrontRegardless()    // or it opens behind the app you are in
        windows[room]?.makeKey()
    }
}
