import AppKit
import XCTest
@testable import FolderIconCore

final class FolderIconRendererTests: XCTestCase {
    func testGeneratedIconHasExpectedSize() {
        let renderer = FolderIconRenderer()
        let image = renderer.render(rule: IconRule.fallback)

        XCTAssertEqual(image.size.width, 512)
        XCTAssertEqual(image.size.height, 512)
        XCTAssertFalse(image.representations.isEmpty)
    }

    func testBundledRulesLoad() throws {
        let rules = try IconRuleStore().loadBundledRules()

        XCTAssertGreaterThanOrEqual(rules.count, 4)
        XCTAssertTrue(rules.contains { $0.id == "design" })
        XCTAssertTrue(rules.contains { $0.id == "code" })
        XCTAssertTrue(rules.contains { $0.id == "finance" })
        XCTAssertTrue(rules.contains { $0.id == "photos" })
    }

    func testBundledSymbolsResolve() throws {
        let rules = try IconRuleStore().loadBundledRules()
        let symbolNames = Set(rules.flatMap(\.availableSymbolNames) + rules.map(\.symbolName))
        let missing = symbolNames
            .filter { NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil }
            .sorted()

        XCTAssertTrue(missing.isEmpty, "Missing SF Symbols: \(missing.joined(separator: ", "))")
    }
}
