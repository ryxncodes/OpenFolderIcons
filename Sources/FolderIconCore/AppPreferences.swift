import Foundation

public struct AppPreferences: Codable, Equatable, Sendable {
    public var isAutoApplyEnabled: Bool
    public var keepsWatchedFoldersInIconView: Bool
    public var launchesAtLogin: Bool
    public var watchedFolderPaths: [String]
    public var excludedFolderNames: [String]

    public init(
        isAutoApplyEnabled: Bool = true,
        keepsWatchedFoldersInIconView: Bool = false,
        launchesAtLogin: Bool = false,
        watchedFolderPaths: [String] = Self.defaultWatchedFolderPaths,
        excludedFolderNames: [String] = [".git", "node_modules", "Library"]
    ) {
        self.isAutoApplyEnabled = isAutoApplyEnabled
        self.keepsWatchedFoldersInIconView = keepsWatchedFoldersInIconView
        self.launchesAtLogin = launchesAtLogin
        self.watchedFolderPaths = watchedFolderPaths
        self.excludedFolderNames = excludedFolderNames
    }

    public static var defaultWatchedFolderPaths: [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ["Desktop", "Documents", "Downloads"]
            .map { home.appendingPathComponent($0).path }
            .filter { FileManager.default.fileExists(atPath: $0) }
    }
}

public final class PreferencesStore {
    private let defaults: UserDefaults
    private let key = "OpenFolderIcons.preferences"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> AppPreferences {
        guard let data = defaults.data(forKey: key),
              let preferences = try? JSONDecoder().decode(AppPreferences.self, from: data) else {
            return AppPreferences()
        }
        return preferences
    }

    public func save(_ preferences: AppPreferences) {
        guard let data = try? JSONEncoder().encode(preferences) else { return }
        defaults.set(data, forKey: key)
    }
}
