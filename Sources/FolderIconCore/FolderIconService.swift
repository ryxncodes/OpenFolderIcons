import AppKit
import Foundation

public enum FolderIconServiceError: Error, LocalizedError {
    case notDirectory(URL)
    case notWritable(URL)
    case applyFailed(URL)

    public var errorDescription: String? {
        switch self {
        case .notDirectory(let url):
            "\(url.path) is not a folder."
        case .notWritable(let url):
            "\(url.path) is not writable."
        case .applyFailed(let url):
            "macOS did not accept the generated icon for \(url.path)."
        }
    }
}

public final class FolderIconService: @unchecked Sendable {
    public let renderer: FolderIconRenderer
    private let imageCache = NSCache<NSString, NSImage>()

    public init(renderer: FolderIconRenderer = FolderIconRenderer()) {
        self.renderer = renderer
    }

    public func apply(rule: IconRule, to folderURL: URL) throws {
        try validateFolder(folderURL)
        let image = cachedImage(for: rule)
        let success = NSWorkspace.shared.setIcon(image, forFile: folderURL.path, options: [])
        if !success {
            throw FolderIconServiceError.applyFailed(folderURL)
        }
        touch(folderURL)
    }

    public func replace(rule: IconRule, to folderURL: URL) throws {
        try validateFolder(folderURL)
        _ = NSWorkspace.shared.setIcon(nil, forFile: folderURL.path, options: [])
        touch(folderURL)
        Thread.sleep(forTimeInterval: 0.08)

        let image = cachedImage(for: rule)
        let success = NSWorkspace.shared.setIcon(image, forFile: folderURL.path, options: [])
        if !success {
            throw FolderIconServiceError.applyFailed(folderURL)
        }
        touch(folderURL)
    }

    public func reset(folderURL: URL) throws {
        try validateFolder(folderURL)
        let success = NSWorkspace.shared.setIcon(nil, forFile: folderURL.path, options: [])
        if !success {
            throw FolderIconServiceError.applyFailed(folderURL)
        }
        touch(folderURL)
    }

    private func validateFolder(_ url: URL) throws {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw FolderIconServiceError.notDirectory(url)
        }
        guard FileManager.default.isWritableFile(atPath: url.path) else {
            throw FolderIconServiceError.notWritable(url)
        }
    }

    private func cachedImage(for rule: IconRule) -> NSImage {
        let key = rule.signature as NSString
        if let cached = imageCache.object(forKey: key) {
            return cached
        }
        let image = renderer.render(rule: rule)
        imageCache.setObject(image, forKey: key)
        return image
    }

    private func touch(_ url: URL) {
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
    }
}
