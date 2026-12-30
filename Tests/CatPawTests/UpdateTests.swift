import XCTest
@testable import CatPaw

final class UpdateTests: XCTestCase {
    func testVersionsCompareAsNumbers() throws {
        func v(_ text: String) throws -> Version { try XCTUnwrap(Version(text)) }
        XCTAssertGreaterThan(try v("2.10"), try v("2.9"))
        XCTAssertGreaterThan(try v("v3.0"), try v("2.99.1"))
        XCTAssertGreaterThan(try v("2.6.1"), try v("2.6"))
        XCTAssertEqual(try v("v2.6"), try v("2.6.0"))
        for text in ["", "v", "nightly", "2.7-beta", "2..1"] { XCTAssertNil(Version(text), text) }
    }

    private func release(tag: String, assets: [String]) throws -> Release {
        try Release(json: JSONSerialization.data(withJSONObject: [
            "tag_name": tag, "html_url": "https://example.com/\(tag)",
            "assets": assets.map { ["name": $0, "browser_download_url": "https://example.com/\($0)"] },
        ]))
    }

    func testPicksTheZippedApp() throws {
        let new = try release(tag: "v2.7", assets: ["CatPaw-2.7.dmg", "CatPaw-2.7.zip"])
        XCTAssertEqual(new.version.description, "2.7")
        XCTAssertEqual(new.archive?.lastPathComponent, "CatPaw-2.7.zip")
    }

    func testReleaseWithoutAZipHasNothingToInstall() throws {
        XCTAssertNil(try release(tag: "v2.6", assets: ["CatPaw-2.6.dmg"]).archive)
        XCTAssertThrowsError(try release(tag: "nightly", assets: []))
    }

    func testRefusesAnAppFromSomeoneElse() throws {
        let stranger = URL(filePath: "/System/Applications/Calculator.app")
        XCTAssertThrowsError(try UpdatePackage.verify(stranger, newerThan: XCTUnwrap(Version("0")))) {
            guard case UpdateError.untrusted = $0 else { return XCTFail("\($0)") }
        }
    }
}
