import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let cat = Cat()
    private let updater = Updater()
    private var statusItem: NSStatusItem!
    private var home: Home!

    /// Set by `CatPaw play <act> [x y]`: perform once, then quit.
    var encore: (act: Act, target: CGPoint?)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Preferences.registerDefaults()
        if let encore {
            cat.onFinish = { NSApp.terminate(nil) }
            return cat.perform(encore.act, at: encore.target)
        }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let icon = statusItem.button
        icon?.image = PawRenderer.menuBarIcon()
        icon?.target = self
        icon?.action = #selector(knock)
        icon?.sendAction(on: [.leftMouseDown, .rightMouseDown])    // like a menu
        NSApp.mainMenu = Self.shortcuts
        home = Home(cat, updater, icon: icon)
        cat.onNapChange = { [weak self] in
            guard let self else { return }
            statusItem.button?.appearsDisabled = cat.isNapping
        }
        updater.isQuiet = { [weak self] in
            guard let self else { return false }
            return !cat.isOut && !cat.isNapping && !home.isOpen
        }
        if Diary().movedIn == nil || Preferences.adopting {
            home.openCertificate { [cat] isAdopted in
                cat.start()
                guard isAdopted else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { cat.perform(.move(.wave)) }
            }
        } else {
            cat.start()
        }
        updater.start()
        if Preferences.testing { home.bench.open() }
    }

    /// Opening the app again shows the panel, in case the menu-bar icon is
    /// hidden behind the notch.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        home?.openPanel()
        return false
    }

    @MainActor @objc private func knock() { home.knock() }

    /// Never seen, but without it ⌘V and ⌘W do nothing.
    private static let shortcuts: NSMenu = {
        let bar = NSMenu()
        func menu(_ items: [(String, Selector, String)]) {
            let menu = NSMenu()
            for (title, action, key) in items { menu.addItem(withTitle: title, action: action, keyEquivalent: key) }
            bar.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = menu
        }
        menu([("Close", #selector(NSWindow.performClose), "w"), ("Quit CatPaw", #selector(NSApplication.terminate), "q")])
        menu([("Undo", Selector(("undo:")), "z"), ("Redo", Selector(("redo:")), "Z"), ("Cut", #selector(NSText.cut), "x"),
              ("Copy", #selector(NSText.copy(_:)), "c"), ("Paste", #selector(NSText.paste), "v"), ("Select All", #selector(NSText.selectAll), "a")])
        return bar
    }()
}
