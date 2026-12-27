import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let cat = Cat()
    private var statusItem: NSStatusItem!
    private var settings: NSWindow?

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
    }

    /// Opening the app again shows Settings, in case the menu-bar icon is
    /// hidden behind the notch.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSettings()
        return false
    }

    // MARK: Menu

    /// Rebuilt on every open so checkmarks and titles are always current.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(item("Come Out and Play", #selector(playAnything), key: "p"))
        for act in Act.toys { menu.addItem(item(act)) }
        menu.addItem(.separator())

        let moves = NSMenu()
        for act in Act.tricks { moves.addItem(item(act)) }
        menu.addItem(withTitle: "Tricks", action: nil, keyEquivalent: "").submenu = moves

        let looks = NSMenu()
        for kind in Design.Kind.offered {
            let item = item(kind.title, #selector(pickDesign))
            item.representedObject = kind
            item.state = kind == Preferences.design?.kind ? .on : .off
            looks.addItem(item)
        }
        looks.addItem(.sectionHeader(title: "Drawn"))
        for coat in Coat.allCases {
            let item = item(coat.title, #selector(pickCoat))
            item.representedObject = coat
            item.state = Preferences.design == nil && coat == Preferences.coat ? .on : .off
            looks.addItem(item)
        }
        menu.addItem(withTitle: "Look", action: nil, keyEquivalent: "").submenu = looks

        let diary = NSMenu()
        for line in Diary().lines { diary.addItem(withTitle: line, action: nil, keyEquivalent: "") }
        let gifts = Gift.allCases.filter { Diary().count($0) > 0 }
        if !gifts.isEmpty {
            diary.addItem(.sectionHeader(title: "Gifts, \(gifts.count) of \(Gift.allCases.count)"))
            for gift in gifts {
                let n = Diary().count(gift)
                let item = diary.addItem(withTitle: n == 1 ? gift.title : "\(gift.title) × \(n)", action: nil, keyEquivalent: "")
                item.image = GiftArtist.icon(gift, by: Preferences.design?.kind.artist.things ?? DrawnThings.self)
            }
        }
        menu.addItem(withTitle: Preferences.name.map { "\($0)’s Diary" } ?? "Diary", action: nil, keyEquivalent: "").submenu = diary

        menu.addItem(.separator())
        menu.addItem(item(cat.isNapping ? "Wake Up" : "Nap for an Hour", #selector(toggleNap)))
        menu.addItem(item("Settings…", #selector(openSettings), key: ","))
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
        guard let coat = sender.representedObject as? Coat else { return }
        Preferences.coat = coat
        Preferences.design = nil
    }

    @objc private func pickDesign(_ sender: NSMenuItem) {
        if let kind = sender.representedObject as? Design.Kind { Preferences.design = Design(kind: kind) }
    }

    @objc private func toggleNap() {
        cat.isNapping ? cat.wakeUp() : cat.toggleNap()
    }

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
