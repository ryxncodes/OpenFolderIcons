import XCTest
@testable import FolderIconCore

final class FolderNameMatcherTests: XCTestCase {
    func testMatchesDesignFolders() {
        let matcher = FolderNameMatcher(rules: sampleRules)

        XCTAssertEqual(matcher.match(folderName: "Figma Assets").id, "design")
        XCTAssertEqual(matcher.match(folderName: "brand-logos").id, "design")
    }

    func testMatchesCodeFolders() {
        let matcher = FolderNameMatcher(rules: sampleRules)

        XCTAssertEqual(matcher.match(folderName: "github repos").id, "code")
        XCTAssertEqual(matcher.match(folderName: "api_server").id, "code")
    }

    func testMatchedFoldersGetStableVisualVariation() {
        let matcher = FolderNameMatcher(rules: sampleRules)

        let codex = matcher.match(folderName: "Codex")
        let github = matcher.match(folderName: "Github")

        XCTAssertEqual(codex.id, "code")
        XCTAssertEqual(github.id, "code")
        XCTAssertEqual(codex, matcher.match(folderName: "Codex"))
        XCTAssertNotEqual(codex.signature, github.signature)
        XCTAssertNotEqual(codex.color + codex.symbolName, github.color + github.symbolName)
    }

    func testUnknownFoldersGetStableVisualVariation() {
        let matcher = FolderNameMatcher(rules: sampleRules)

        let roblox = matcher.match(folderName: "Roblox")
        let personal = matcher.match(folderName: "Personal")

        XCTAssertEqual(roblox.id, IconRule.fallback.id)
        XCTAssertEqual(roblox, matcher.match(folderName: "Roblox"))
        XCTAssertNotEqual(roblox.signature, personal.signature)
        XCTAssertNotEqual(roblox.color + roblox.symbolName, personal.color + personal.symbolName)
    }

    func testMatchesFinanceFolders() {
        let matcher = FolderNameMatcher(rules: sampleRules)

        XCTAssertEqual(matcher.match(folderName: "2026 taxes").id, "finance")
        XCTAssertEqual(matcher.match(folderName: "client invoices").id, "finance")
    }

    func testMatchesPhotosFolders() {
        let matcher = FolderNameMatcher(rules: sampleRules)

        XCTAssertEqual(matcher.match(folderName: "Camera Photos").id, "photos")
        XCTAssertEqual(matcher.match(folderName: "screenshots").id, "photos")
    }

    func testMatchesMiscFoldersBeforeProjectFolders() {
        let matcher = FolderNameMatcher(rules: sampleRules)

        XCTAssertEqual(matcher.match(folderName: "Random Projects").id, "misc")
        XCTAssertEqual(matcher.match(folderName: "Misc Stuff").id, "misc")
    }

    func testFallsBackForUnknownFolders() {
        let matcher = FolderNameMatcher(rules: sampleRules)

        XCTAssertEqual(matcher.match(folderName: "Unclassified Nonsense").id, IconRule.fallback.id)
    }

    private var sampleRules: [IconRule] {
        [
            IconRule(id: "misc", displayName: "Misc", keywords: ["misc", "random", "stuff"], color: "#94A3B8", symbolName: "square.grid.2x2.fill"),
            IconRule(id: "design", displayName: "Design", keywords: ["figma", "asset", "assets", "brand", "logo"], color: "#B86BFF", symbolName: "paintpalette.fill"),
            IconRule(
                id: "code",
                displayName: "Code",
                keywords: ["codex", "github", "api", "server", "repo", "repos"],
                color: "#37A2FF",
                symbolName: "chevron.left.forwardslash.chevron.right",
                colors: ["#37A2FF", "#4F7DFF", "#00A7E1", "#14B8A6"],
                symbolNames: ["chevron.left.forwardslash.chevron.right", "curlybraces", "terminal.fill", "hammer.fill"]
            ),
            IconRule(id: "work", displayName: "Work", keywords: ["project", "projects"], color: "#4361EE", symbolName: "briefcase.fill"),
            IconRule(id: "finance", displayName: "Finance", keywords: ["tax", "taxes", "invoice", "invoices"], color: "#3CB371", symbolName: "dollarsign.circle.fill"),
            IconRule(id: "photos", displayName: "Photos", keywords: ["photo", "photos", "camera", "screenshot", "screenshots"], color: "#FF7A59", symbolName: "photo.fill")
        ]
    }
}
