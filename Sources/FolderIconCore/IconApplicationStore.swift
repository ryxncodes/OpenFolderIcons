import Foundation

public final class IconApplicationStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "OpenFolderIcons.appliedSignatures"
    private let rerollKey = "OpenFolderIcons.rerollSeeds"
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
}

private extension NSLock {
    func withLock<T>(_ work: () -> T) -> T {
        lock()
        defer { unlock() }
        return work()
    }
}
