import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let cat = Cat()
    private let updater = Updater()
    private var isMenuOpen = false
    private var statusItem: NSStatusItem!
    private var settings: NSWindow?
    private lazy var bench = TestBench(cat)

    /// Set by `CatPaw play <act> [x y]`: perform once, then quit.
    var encore: (act: Act, target: CGPoint?)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Preferences.registerDefaults()
        if let encore {
            cat.onFinish = { NSApp.terminate(nil) }
            return cat.perform(encore.act, at: encore.target)
        }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "CatPaw")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        cat.onNapChange = { [weak self] in
            guard let self else { return }
            statusItem.button?.appearsDisabled = cat.isNapping
        }
        cat.start()
        updater.isQuiet = { [weak self] in
            guard let self else { return false }
            return !cat.isOut && !cat.isNapping && !isMenuOpen && settings?.isVisible != true && !bench.isOpen
        }
        updater.start()
        if Preferences.testing { bench.open() }
    }

    /// Opening the app again shows Settings, in case the menu-bar icon is
    /// hidden behind the notch.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSettings()
        return false
    }

    // MARK: Menu

    func menuWillOpen(_ menu: NSMenu) { isMenuOpen = true }
    func menuDidClose(_ menu: NSMenu) { isMenuOpen = false }

    /// Rebuilt on every open so checkmarks and titles are always current.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(item("Come Out and Play", #selector(playAnything), key: "p"))
        for act in Act.toys { menu.addItem(item(act)) }
        menu.addItem(.separator())

        let moves = NSMenu()
        for act in Act.tricks { moves.addItem(item(act)) }
        menu.addItem(withTitle: "Tricks", action: nil, keyEquivalent: "").submenu = moves

        let coats = NSMenu()
        for coat in Coat.choices {
            let item = item(coat.title, #selector(pickCoat))
            item.representedObject = coat
            item.state = coat == Preferences.coat ? .on : .off
            coats.addItem(item)
        }
        menu.addItem(withTitle: "Coat", action: nil, keyEquivalent: "").submenu = coats

        let diary = NSMenu()
        for line in Diary().lines { diary.addItem(withTitle: line, action: nil, keyEquivalent: "") }
        let gifts = Diary().keepsakes
        if !gifts.isEmpty {
            diary.addItem(.sectionHeader(title: "Gifts, \(gifts.count) of \(Gift.allCases.count)"))
            for gift in gifts {
                let n = Diary().count(gift)
                let item = diary.addItem(withTitle: n == 1 ? gift.title : "\(gift.title) × \(n)", action: nil, keyEquivalent: "")
                item.image = GiftArtist.icon(gift)
            }
        }
        menu.addItem(withTitle: Preferences.name.map { "\($0)’s Diary" } ?? "Diary", action: nil, keyEquivalent: "").submenu = diary

        menu.addItem(.separator())
        menu.addItem(item(cat.isNapping ? "Wake Up" : "Nap for an Hour", #selector(toggleNap)))
        // Not for everyone: hold Option to find it.
        if bench.isOpen || Preferences.testing || NSEvent.modifierFlags.contains(.option) {
            let item = item("Test Panel", #selector(toggleBench), key: "t")
            item.state = bench.isOpen ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(item("Settings…", #selector(openSettings), key: ","))
        if UpdatePackage.isSupported {
            let title = updater.available.map { "Update to CatPaw \($0.version)…" } ?? "Check for Updates…"
            // Without an action it is grayed out.
            menu.addItem(updater.isBusy ? NSMenuItem(title: "Checking for Updates…", action: nil, keyEquivalent: "")
                                        : item(title, #selector(checkForUpdates)))
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit CatPaw", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
    }

    private func item(_ act: Act) -> NSMenuItem {
        let item = item(act.title, #selector(playAct))
        item.representedObject = act
        return item
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func playAnything() { cat.perform() }

    @objc private func playAct(_ sender: NSMenuItem) { cat.perform(sender.representedObject as? Act) }

    @objc private func pickCoat(_ sender: NSMenuItem) {
        if let coat = sender.representedObject as? Coat { Preferences.coat = coat }
    }

    @objc private func toggleNap() {
        cat.isNapping ? cat.wakeUp() : cat.toggleNap()
    }

    @MainActor @objc private func checkForUpdates() { updater.checkNow() }

    @objc private func toggleBench() { bench.isOpen ? bench.close() : bench.open() }

    @objc private func openSettings() {
        if settings == nil {
            let host = NSHostingController(rootView: SettingsView(showMe: { [cat] in cat.perform() }))
            let window = NSWindow(contentViewController: host)
            window.title = "CatPaw Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settings = window
        }
        NSApp.activate()
        settings?.makeKeyAndOrderFront(nil)
    }
}
