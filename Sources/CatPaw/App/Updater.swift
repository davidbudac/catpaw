import AppKit
import OSLog

/// Looks for a new release about once a day and moves the cat into it while
/// nobody is looking.
@MainActor
final class Updater {
    /// Whether the app may quit and reopen without anyone noticing.
    var isQuiet: () -> Bool = { true }
    /// Tells the person in front of the Mac something, and waits for the answer.
    var tell: (Notice) async -> Notice.Answer = { _ in .no }
    /// Called when either of these two changes.
    var onChange: () -> Void = {}

    /// A newer release that is not installed yet.
    private(set) var available: Release? { didSet { onChange() } }
    private(set) var isBusy = false { didSet { onChange() } }

    /// Downloaded and verified, waiting for a quiet moment.
    private var ready: URL?
    private var timer: Timer?

    private static let day: TimeInterval = 24 * 60 * 60
    private static let current = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        .flatMap(Version.init)

    nonisolated init() {}

    func start() {
        guard UpdatePackage.isSupported else { return }
        schedule(in: 15)
    }

    private func schedule(in delay: TimeInterval) {
        timer?.invalidate()
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor in await self?.tick() }
        }
        timer.tolerance = delay / 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() async {
        defer { schedule(in: ready == nil ? 60 * 60 : 30) }
        guard Preferences.updates, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            if ready == nil, abs(Preferences.lastUpdateCheck.timeIntervalSinceNow) >= Self.day {
                try await look()
                if UpdatePackage.canReplaceApp { try await download() }
            }
            // The setting may have changed during the download.
            if ready != nil, Preferences.updates, isQuiet() { try moveIn() }
        } catch {
            // It stays in the panel, and there is always tomorrow.
            Logger(subsystem: "cz.davidbudac.catpaw", category: "updates")
                .error("Could not update: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func look() async throws {
        guard let current = Self.current else { throw UpdateError.unreadable }
        let release = try await UpdatePackage.latestRelease(from: Preferences.updateFeed)
        Preferences.lastUpdateCheck = Date()
        available = release.version > current ? release : nil
    }

    private func download() async throws {
        guard ready == nil, let current = Self.current, let archive = available?.archive else { return }
        ready = try await UpdatePackage.fetch(archive, newerThan: current)
    }

    private func moveIn() throws {
        guard let app = ready, let current = Self.current else { return }
        ready = nil
        // It may have been lying around for hours.
        try UpdatePackage.verify(app, newerThan: current)
        try UpdatePackage.install(app)
        try UpdatePackage.openAfterExit()
        NSApp.terminate(nil)
    }

    // MARK: When asked

    func checkNow() {
        guard !isBusy else { return }
        isBusy = true
        Task {
            defer { isBusy = false }
            do {
                if ready == nil { try await look() }
                guard let release = available else {
                    return _ = await tell(Notice(mood: .asleep, title: "CatPaw is up to date",
                                                 text: "\(Self.current?.description ?? "This") is the latest version.", no: "OK"))
                }
                try await offer(release)
            } catch {
                let trouble = Notice(mood: .sheepish, title: "CatPaw could not update", text: error.localizedDescription, no: "OK")
                guard let release = available else { return _ = await tell(trouble) }
                if await tell(trouble.offering("Open download page")) == .yes { NSWorkspace.shared.open(release.page) }
            }
        }
    }

    private func offer(_ release: Release) async throws {
        let canInstall = release.archive != nil && UpdatePackage.canReplaceApp
        var news = Notice(mood: .holding, title: "CatPaw \(release.version) is out",
                          text: "You have \(Self.current?.description ?? "an older version").", no: "Later")
        news.yes = canInstall ? "Install and reopen" : "Open download page"
        news.more = canInstall ? "What’s new" : nil
        let answer = await tell(news)
        if answer == .more || (answer == .yes && !canInstall) {
            NSWorkspace.shared.open(release.page)
        } else if answer == .yes {
            try await download()
            try moveIn()
        }
    }
}
