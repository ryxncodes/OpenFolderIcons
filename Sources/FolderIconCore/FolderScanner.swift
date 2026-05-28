import Foundation

public struct FolderScanner: Sendable {
    public init() {}

    public func childFolders(in watchedFolder: URL, excluding excludedNames: Set<String>) -> [URL] {
        guard let children = try? FileManager.default.contentsOfDirectory(
            at: watchedFolder,
            includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey],
            options: [.skipsPackageDescendants]
        ) else {
            return []
        }

        return children.filter { url in
            guard !excludedNames.contains(url.lastPathComponent) else { return false }
            guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isHiddenKey]) else { return false }
            return values.isDirectory == true && values.isHidden != true
        }
    }
}
