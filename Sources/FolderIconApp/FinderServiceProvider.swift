import AppKit
import FolderIconCore

final class FinderServiceProvider: NSObject {
    private let matcher: () -> FolderNameMatcher
    private let iconService: FolderIconService
    private let applicationStore: IconApplicationStore
    private let finderViewPreserver: FinderViewPreserver
    private let queue = DispatchQueue(label: "dev.openfoldericons.services", qos: .userInitiated)

    init(
        matcher: @escaping () -> FolderNameMatcher,
        iconService: FolderIconService,
        applicationStore: IconApplicationStore,
        finderViewPreserver: FinderViewPreserver = FinderViewPreserver()
    ) {
        self.matcher = matcher
        self.iconService = iconService
        self.applicationStore = applicationStore
        self.finderViewPreserver = finderViewPreserver
    }

    @objc func applyFolderIcon(
        _ pasteboard: NSPasteboard,
        userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString>
    ) {
        let urls = folderURLs(from: pasteboard)
        guard !urls.isEmpty else {
            error.pointee = "Select one or more folders in Finder." as NSString
            return
        }

        let matcher = matcher()
        let iconService = iconService
        let applicationStore = applicationStore
        let finderViewPreserver = finderViewPreserver
        queue.async {
            for url in urls {
                let rule = matcher.match(folderName: url.lastPathComponent)
                do {
                    try iconService.replace(rule: rule, to: url)
                    applicationStore.mark(folderURL: url, signature: rule.signature)
                } catch {
                    applicationStore.clear(folderURL: url)
                }
            }
            finderViewPreserver.refresh(folderURLs: urls)
        }
    }

    @objc func resetFolderIcon(
        _ pasteboard: NSPasteboard,
        userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString>
    ) {
        let urls = folderURLs(from: pasteboard)
        guard !urls.isEmpty else {
            error.pointee = "Select one or more folders in Finder." as NSString
            return
        }

        let iconService = iconService
        let applicationStore = applicationStore
        let finderViewPreserver = finderViewPreserver
        queue.async {
            for url in urls {
                try? iconService.reset(folderURL: url)
                applicationStore.clear(folderURL: url)
            }
            finderViewPreserver.refresh(folderURLs: urls)
        }
    }

    @objc func rerollFolderIcon(
        _ pasteboard: NSPasteboard,
        userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString>
    ) {
        let urls = folderURLs(from: pasteboard)
        guard !urls.isEmpty else {
            error.pointee = "Select one or more folders in Finder." as NSString
            return
        }

        let matcher = matcher()
        let iconService = iconService
        let applicationStore = applicationStore
        let finderViewPreserver = finderViewPreserver
        queue.async {
            for url in urls {
                let seed = applicationStore.incrementRerollSeed(for: url)
                let rule = matcher.match(folderName: url.lastPathComponent, variantSeed: seed)
                do {
                    try iconService.replace(rule: rule, to: url)
                    applicationStore.mark(folderURL: url, signature: rule.signature)
                } catch {
                    applicationStore.clear(folderURL: url)
                }
            }
            finderViewPreserver.refresh(folderURLs: urls)
        }
    }

    private func folderURLs(from pasteboard: NSPasteboard) -> [URL] {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL] ?? []
        return urls.filter { url in
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
        }
    }
}
