import Foundation

public struct FolderIconOverride: Codable, Equatable, Sendable {
    public let color: String
    public let symbolName: String

    public init(color: String, symbolName: String) {
        self.color = color
        self.symbolName = symbolName
    }
}

public final class IconApplicationStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "OpenFolderIcons.appliedSignatures"
    private let rerollKey = "OpenFolderIcons.rerollSeeds"
    private let overrideKey = "OpenFolderIcons.manualOverrides"
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func signature(for folderURL: URL) -> String? {
        lock.withLock {
            dictionary()[folderURL.path]
        }
    }

    public func mark(folderURL: URL, signature: String) {
        lock.withLock {
            var values = dictionary()
            values[folderURL.path] = signature
            defaults.set(values, forKey: key)
        }
    }

    public func clear(folderURL: URL) {
        lock.withLock {
            var values = dictionary()
            values.removeValue(forKey: folderURL.path)
            defaults.set(values, forKey: key)
        }
    }

    public func iconOverride(for folderURL: URL) -> FolderIconOverride? {
        lock.withLock {
            overrideDictionary()[folderURL.path]
        }
    }

    public func setIconOverride(_ override: FolderIconOverride, for folderURL: URL) {
        lock.withLock {
            var values = overrideDictionary()
            values[folderURL.path] = override
            saveOverrideDictionary(values)
        }
    }

    public func clearIconOverride(for folderURL: URL) {
        lock.withLock {
            var values = overrideDictionary()
            values.removeValue(forKey: folderURL.path)
            saveOverrideDictionary(values)
        }
    }

    public func rerollSeed(for folderURL: URL) -> Int {
        lock.withLock {
            rerollDictionary()[folderURL.path] ?? 0
        }
    }

    @discardableResult
    public func incrementRerollSeed(for folderURL: URL) -> Int {
        lock.withLock {
            var values = rerollDictionary()
            let next = (values[folderURL.path] ?? 0) + 1
            values[folderURL.path] = next
            defaults.set(values, forKey: rerollKey)
            return next
        }
    }

    private func dictionary() -> [String: String] {
        defaults.dictionary(forKey: key) as? [String: String] ?? [:]
    }

    private func rerollDictionary() -> [String: Int] {
        defaults.dictionary(forKey: rerollKey) as? [String: Int] ?? [:]
    }

    private func overrideDictionary() -> [String: FolderIconOverride] {
        guard let data = defaults.data(forKey: overrideKey),
              let values = try? JSONDecoder().decode([String: FolderIconOverride].self, from: data) else {
            return [:]
        }
        return values
    }

    private func saveOverrideDictionary(_ values: [String: FolderIconOverride]) {
        guard let data = try? JSONEncoder().encode(values) else { return }
        defaults.set(data, forKey: overrideKey)
    }
}

private extension NSLock {
    func withLock<T>(_ work: () -> T) -> T {
        lock()
        defer { unlock() }
        return work()
    }
}
