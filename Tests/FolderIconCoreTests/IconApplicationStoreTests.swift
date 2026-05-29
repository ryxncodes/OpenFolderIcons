import XCTest
@testable import FolderIconCore

final class IconApplicationStoreTests: XCTestCase {
    func testStoresAndClearsManualIconOverride() {
        let suiteName = "OpenFolderIconsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer {
            defaults.removePersistentDomain(forName: suiteName)
        }

        let store = IconApplicationStore(defaults: defaults)
        let folderURL = URL(fileURLWithPath: "/tmp/OpenFolderIconsTests/Manual")
        let override = FolderIconOverride(color: "#F97316", symbolName: "hammer.fill")

        XCTAssertNil(store.iconOverride(for: folderURL))

        store.setIconOverride(override, for: folderURL)
        XCTAssertEqual(store.iconOverride(for: folderURL), override)

        store.clearIconOverride(for: folderURL)
        XCTAssertNil(store.iconOverride(for: folderURL))
    }
}
