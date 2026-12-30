import Foundation

/// "2.10" is newer than "2.9", which comparing text would get wrong.
struct Version: Comparable, CustomStringConvertible {
    let description: String
    private let parts: [Int]

    /// Takes a version or its git tag. `nil` for anything but numbers and dots.
    init?(_ text: String) {
        description = text.hasPrefix("v") ? String(text.dropFirst()) : text
        let parts = description.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.allSatisfy({ $0 != nil }) else { return nil }
        self.parts = parts.compactMap { $0 }
    }

    static func == (a: Version, b: Version) -> Bool { !(a < b) && !(b < a) }

    static func < (a: Version, b: Version) -> Bool {
        for i in 0..<max(a.parts.count, b.parts.count) {
            let x = i < a.parts.count ? a.parts[i] : 0, y = i < b.parts.count ? b.parts[i] : 0
            if x != y { return x < y }
        }
        return false
    }
}

/// A release as GitHub describes it.
struct Release {
    let version: Version
    let page: URL
    /// The zipped app, if the release has one. The disk image is for people.
    let archive: URL?

    init(json: Data) throws {
        struct Payload: Decodable {
            struct Asset: Decodable {
                let name: String
                let browser_download_url: URL
            }
            let tag_name: String
            let html_url: URL
            let assets: [Asset]
        }
        let payload = try JSONDecoder().decode(Payload.self, from: json)
        guard let version = Version(payload.tag_name) else { throw UpdateError.unreadable }
        self.version = version
        page = payload.html_url
        archive = payload.assets.first { $0.name == "CatPaw-\(version).zip" }?.browser_download_url
    }
}

enum UpdateError: LocalizedError {
    case unreachable, unreadable, untrusted, notNewer, needsNewerSystem

    var errorDescription: String? {
        switch self {
        case .unreachable: "GitHub didn’t answer. Try again later."
        case .unreadable: "The release on GitHub couldn’t be read."
        case .untrusted: "The download isn’t signed by the maker of this app, so it was not installed."
        case .notNewer: "The download isn’t newer than this version."
        case .needsNewerSystem: "The new version needs a newer macOS."
        }
    }
}
