import Foundation
import Security

/// Fetching, checking and swapping in a new copy of the app. Nothing is
/// replaced unless the new copy is signed by whoever signed this one.
enum UpdatePackage {
    /// Only a packaged app with a Developer ID can tell a genuine update from a
    /// fake one. That leaves out `swift run` and local builds.
    static let isSupported = Bundle.main.bundleURL.pathExtension == "app" && isDeveloperIDSigned

    /// False on a disk image, or in a folder that belongs to an administrator.
    static var canReplaceApp: Bool {
        let app = Bundle.main.bundleURL
        return FileManager.default.isWritableFile(atPath: app.path)
            && FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path)
    }

    static func latestRelease(from feed: URL) async throws -> Release {
        var request = URLRequest(url: feed, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        try check(response)
        return try Release(json: data)
    }

    /// Downloads and unpacks next to the installed app, on the same volume, so
    /// that the swap is a rename. Returns the verified new app.
    static func fetch(_ archive: URL, newerThan current: Version) async throws -> URL {
        let (zip, response) = try await URLSession.shared.download(from: archive)
        defer { try? FileManager.default.removeItem(at: zip) }
        try check(response)
        let folder = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                 appropriateFor: Bundle.main.bundleURL, create: true)
        do {
            let ditto = Process()
            ditto.executableURL = URL(filePath: "/usr/bin/ditto")
            ditto.arguments = ["-x", "-k", zip.path, folder.path]
            try ditto.run()
            ditto.waitUntilExit()
            guard ditto.terminationStatus == 0 else { throw UpdateError.unreadable }
            let app = folder.appending(path: "CatPaw.app")
            try verify(app, newerThan: current)
            return app
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    static func verify(_ app: URL, newerThan current: Version) throws {
        var code: SecStaticCode?
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckNestedCode | kSecCSCheckAllArchitectures)
        guard let own = ownRequirement,
              SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, flags, own) == errSecSuccess
        else { throw UpdateError.untrusted }

        // Read only now that the signature vouches for it.
        let plist = try PropertyListSerialization.propertyList(
            from: Data(contentsOf: app.appending(path: "Contents/Info.plist")), format: nil) as? [String: Any]
        guard let version = (plist?["CFBundleShortVersionString"] as? String).flatMap(Version.init) else {
            throw UpdateError.unreadable
        }
        guard version > current else { throw UpdateError.notNewer }
        let system = ProcessInfo.processInfo.operatingSystemVersion
        if let needed = (plist?["LSMinimumSystemVersion"] as? String).flatMap(Version.init),
           let running = Version("\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)"), running < needed {
            throw UpdateError.needsNewerSystem
        }
    }

    /// Puts the new app where this one is. The running copy keeps going until
    /// it quits.
    static func install(_ app: URL) throws {
        _ = try FileManager.default.replaceItemAt(Bundle.main.bundleURL, withItemAt: app, options: .usingNewMetadataOnly)
        try? FileManager.default.removeItem(at: app.deletingLastPathComponent())
    }

    /// Leaves a helper behind that opens the app once this process is gone, in
    /// the background so it doesn't take the keyboard from anyone.
    static func openAfterExit() throws {
        let helper = Process()
        helper.executableURL = URL(filePath: "/bin/sh")
        helper.arguments = ["-c", #"while kill -0 "$1" 2>/dev/null; do sleep 0.2; done; exec /usr/bin/open -g "$2""#, "sh",
                            String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundleURL.path]
        try helper.run()
    }

    private static func check(_ response: URLResponse) throws {
        if let http = response as? HTTPURLResponse, http.statusCode != 200 { throw UpdateError.unreachable }
    }

    // MARK: Signature

    private static var ownCode: SecStaticCode? {
        var code: SecCode?, onDisk: SecStaticCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &onDisk) == errSecSuccess else { return nil }
        return onDisk
    }

    /// Same bundle identifier, same Developer ID team. Read once at launch, by
    /// way of `isSupported`, before anything on disk has changed.
    private static let ownRequirement: SecRequirement? = {
        var requirement: SecRequirement?
        guard let ownCode, SecCodeCopyDesignatedRequirement(ownCode, [], &requirement) == errSecSuccess else { return nil }
        return requirement
    }()

    private static let isDeveloperIDSigned: Bool = {
        // The certificate extension that marks a Developer ID Application.
        let rule = "anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"
        var requirement: SecRequirement?
        guard let ownCode, ownRequirement != nil,
              SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess else { return false }
        return SecStaticCodeCheckValidity(ownCode, [], requirement) == errSecSuccess
    }()
}
