import AppKit
import FolderIconCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let preferencesStore = PreferencesStore()
    private let ruleStore = IconRuleStore()
    private let scanner = FolderScanner()
    private let iconService = FolderIconService()
    private let applicationStore = IconApplicationStore()
    private let finderViewPreserver = FinderViewPreserver()
    private let launchAtLoginManager = LaunchAtLoginManager()
    private let iconWorkQueue = DispatchQueue(label: "dev.openfoldericons.icon-work", qos: .utility)

    private var matcher = FolderNameMatcher(rules: [.fallback])
    private var preferences = AppPreferences()
    private var watcher: FolderWatcher?
    private var settingsWindowController: SettingsWindowController?
    private var previewWindowController: PreviewWindowController?
    private var editorWindowController: FolderIconEditorWindowController?
    private var finderServiceProvider: FinderServiceProvider?
    private var pendingChangedURLs = Set<URL>()
    private var debounceWorkItem: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        preferences = preferencesStore.load()
        preferences.launchesAtLogin = launchAtLoginManager.isEnabled
        matcher = FolderNameMatcher(rules: (try? ruleStore.loadBundledRules()) ?? [.fallback])
        configureStatusItem()
        configureFinderServices()
        restartWatcher()
    }

    private func configureStatusItem() {
        statusItem.button?.image = NSImage(systemSymbolName: "folder.badge.gearshape", accessibilityDescription: "Open Folder Icons")

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open Folder Icons", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "Preview Icons...", action: #selector(openPreview), keyEquivalent: "p"))
        menu.addItem(NSMenuItem(title: "Edit Folder Icon...", action: #selector(openFolderIconEditorFromMenu), keyEquivalent: "i"))
        menu.addItem(NSMenuItem(title: "Apply Icons Now", action: #selector(applyIconsNow), keyEquivalent: "a"))
        menu.addItem(NSMenuItem(title: "Re-roll Icons In Watched Folders", action: #selector(rerollIcons), keyEquivalent: "e"))
        menu.addItem(NSMenuItem(title: "Reset Icons In Watched Folders", action: #selector(resetIcons), keyEquivalent: "r"))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    private func configureFinderServices() {
        let provider = FinderServiceProvider(
            matcher: { [weak self] in self?.matcher ?? FolderNameMatcher(rules: [.fallback]) },
            iconService: iconService,
            applicationStore: applicationStore,
            finderViewPreserver: finderViewPreserver,
            editHandler: { [weak self] urls in
                guard let self, let url = urls.first else { return }
                openEditor(for: url)
            }
        )
        finderServiceProvider = provider
        NSApp.servicesProvider = provider
        NSUpdateDynamicServices()
    }

    @objc private func openSettings() {
        let controller = settingsWindowController ?? SettingsWindowController(
            preferences: preferences,
            onSave: { [weak self] updated in
                guard let self else { return }
                var saved = updated
                try? launchAtLoginManager.setEnabled(updated.launchesAtLogin)
                saved.launchesAtLogin = launchAtLoginManager.isEnabled
                preferences = saved
                preferencesStore.save(saved)
                restartWatcher()
            }
        )
        settingsWindowController = controller
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
    }

    @objc private func openPreview() {
        let sampleNames = previewNames()
        let controller = previewWindowController ?? PreviewWindowController(
            names: sampleNames,
            matcher: matcher,
            renderer: iconService.renderer
        )
        controller.update(names: sampleNames, matcher: matcher)
        previewWindowController = controller
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
    }

    @objc private func openFolderIconEditorFromMenu() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        openEditor(for: url)
    }

    private func openEditor(for folderURL: URL) {
        let currentRule = currentRule(for: folderURL)
        let controller = FolderIconEditorWindowController(
            folderURL: folderURL,
            initialRule: currentRule,
            availableSymbols: availableSymbols(for: currentRule),
            renderer: iconService.renderer,
            onApply: { [weak self] url, override in
                self?.applyManualOverride(override, to: url)
            },
            onReset: { [weak self] url in
                self?.clearManualOverride(for: url)
            }
        )
        editorWindowController = controller
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
    }

    @objc private func applyIconsNow() {
        queueIconApply(for: preferences.watchedFolderPaths.map(URL.init(fileURLWithPath:)), force: true, preserveFinderView: true)
    }

    @objc private func rerollIcons() {
        let watchedFolders = preferences.watchedFolderPaths.map(URL.init(fileURLWithPath:))
        let excluded = Set(preferences.excludedFolderNames)
        let matcher = matcher
        let scanner = scanner
        let iconService = iconService
        let applicationStore = applicationStore
        let finderViewPreserver = finderViewPreserver
        let keepIconView = preferences.keepsWatchedFoldersInIconView
        let finderViewSnapshot = finderViewPreserver.captureFrontWindow()

        iconWorkQueue.async {
            for watchedFolder in watchedFolders {
                autoreleasepool {
                    for folder in scanner.childFolders(in: watchedFolder, excluding: excluded) {
                        let seed = applicationStore.incrementRerollSeed(for: folder)
                        let rule = matcher.match(folderName: folder.lastPathComponent, variantSeed: seed)
                        do {
                            try iconService.apply(rule: rule, to: folder)
                            applicationStore.mark(folderURL: folder, signature: rule.signature)
                        } catch {
                            applicationStore.clear(folderURL: folder)
                        }
                    }
                }
            }
            if keepIconView {
                finderViewPreserver.setIconView(for: watchedFolders)
            } else {
                finderViewPreserver.restore(finderViewSnapshot)
            }
        }
    }

    @objc private func resetIcons() {
        let watchedFolders = preferences.watchedFolderPaths.map(URL.init(fileURLWithPath:))
        let excluded = Set(preferences.excludedFolderNames)
        let scanner = scanner
        let iconService = iconService
        let applicationStore = applicationStore
        let finderViewPreserver = finderViewPreserver
        let keepIconView = preferences.keepsWatchedFoldersInIconView
        let finderViewSnapshot = finderViewPreserver.captureFrontWindow()

        iconWorkQueue.async {
            for watchedFolder in watchedFolders {
                for folder in scanner.childFolders(in: watchedFolder, excluding: excluded) {
                    try? iconService.reset(folderURL: folder)
                    applicationStore.clear(folderURL: folder)
                }
            }
            if keepIconView {
                finderViewPreserver.setIconView(for: watchedFolders)
            } else {
                finderViewPreserver.restore(finderViewSnapshot)
            }
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func restartWatcher() {
        watcher?.stop()
        guard preferences.isAutoApplyEnabled else { return }
        watcher = FolderWatcher(paths: preferences.watchedFolderPaths) { [weak self] changedURLs in
            DispatchQueue.main.async {
                self?.queueIconApply(for: changedURLs, force: false, preserveFinderView: false)
            }
        }
        watcher?.start()
    }

    private func queueIconApply(for urls: [URL], force: Bool, preserveFinderView: Bool) {
        if force {
            pendingChangedURLs.removeAll()
            runIconApply(for: urls, force: true, preserveFinderView: preserveFinderView)
            return
        }

        pendingChangedURLs.formUnion(urls)
        debounceWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let urls = Array(pendingChangedURLs)
            pendingChangedURLs.removeAll()
            runIconApply(for: urls, force: false, preserveFinderView: preserveFinderView)
        }
        debounceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: workItem)
    }

    private func runIconApply(for urls: [URL], force: Bool, preserveFinderView: Bool) {
        let watchedFolders = preferences.watchedFolderPaths.map(URL.init(fileURLWithPath:))
        let excluded = Set(preferences.excludedFolderNames)
        let matcher = matcher
        let scanner = scanner
        let iconService = iconService
        let applicationStore = applicationStore
        let finderViewPreserver = finderViewPreserver
        let keepIconView = preferences.keepsWatchedFoldersInIconView
        let finderViewSnapshot = preserveFinderView ? finderViewPreserver.captureFrontWindow() : nil

        iconWorkQueue.async {
            Self.applyIcons(
                in: urls,
                watchedFolders: watchedFolders,
                excluded: excluded,
                matcher: matcher,
                scanner: scanner,
                iconService: iconService,
                applicationStore: applicationStore,
                force: force
            )
            if keepIconView {
                finderViewPreserver.setIconView(for: watchedFolders)
            } else {
                finderViewPreserver.restore(finderViewSnapshot)
            }
        }
    }

    private nonisolated static func applyIcons(
        in urls: [URL],
        watchedFolders: [URL],
        excluded: Set<String>,
        matcher: FolderNameMatcher,
        scanner: FolderScanner,
        iconService: FolderIconService,
        applicationStore: IconApplicationStore,
        force: Bool
    ) {
        let foldersToScan = urls.isEmpty ? watchedFolders : watchedFolders.filter { watched in
            urls.contains { changed in
                changed.path == watched.path || changed.path.hasPrefix(watched.path + "/")
            }
        }

        for watchedFolder in foldersToScan {
            autoreleasepool {
                for folder in scanner.childFolders(in: watchedFolder, excluding: excluded) {
                    let seed = applicationStore.rerollSeed(for: folder)
                    let rule = applicationStore.iconOverride(for: folder).map {
                        matcher.overrideRule(for: folder.lastPathComponent, override: $0)
                    } ?? matcher.match(folderName: folder.lastPathComponent, variantSeed: seed)
                    guard force || applicationStore.signature(for: folder) != rule.signature else {
                        continue
                    }
                    do {
                        try iconService.apply(rule: rule, to: folder)
                        applicationStore.mark(folderURL: folder, signature: rule.signature)
                    } catch {
                        applicationStore.clear(folderURL: folder)
                    }
                }
            }
        }
    }

    private func previewNames() -> [String] {
        let excluded = Set(preferences.excludedFolderNames)
        let watchedFolderNames = preferences.watchedFolderPaths
            .map(URL.init(fileURLWithPath:))
            .flatMap { scanner.childFolders(in: $0, excluding: excluded).map(\.lastPathComponent) }

        let defaults = [
            "Admin", "AI", "ChatGPT", "Codex", "Github", "Design", "Dev", "Favorites",
            "Movies", "Music", "Recipes", "Sales", "Taxes", "Travel", "Screenshots",
            "Photos", "School", "Home", "Legal", "Personal", "Roblox", "Roblox-Style-Battle"
        ]

        return Array(NSOrderedSet(array: watchedFolderNames + defaults)) as? [String] ?? defaults
    }

    private func applyManualOverride(_ override: FolderIconOverride, to folderURL: URL) {
        applicationStore.setIconOverride(override, for: folderURL)
        let rule = matcher.overrideRule(for: folderURL.lastPathComponent, override: override)
        iconWorkQueue.async { [iconService, applicationStore, finderViewPreserver] in
            do {
                try iconService.replace(rule: rule, to: folderURL)
                applicationStore.mark(folderURL: folderURL, signature: rule.signature)
            } catch {
                applicationStore.clear(folderURL: folderURL)
            }
            finderViewPreserver.refresh(folderURLs: [folderURL])
        }
    }

    private func clearManualOverride(for folderURL: URL) {
        applicationStore.clearIconOverride(for: folderURL)
        let seed = applicationStore.rerollSeed(for: folderURL)
        let rule = matcher.match(folderName: folderURL.lastPathComponent, variantSeed: seed)
        iconWorkQueue.async { [iconService, applicationStore, finderViewPreserver] in
            do {
                try iconService.replace(rule: rule, to: folderURL)
                applicationStore.mark(folderURL: folderURL, signature: rule.signature)
            } catch {
                applicationStore.clear(folderURL: folderURL)
            }
            finderViewPreserver.refresh(folderURLs: [folderURL])
        }
    }

    private func currentRule(for folderURL: URL) -> IconRule {
        if let override = applicationStore.iconOverride(for: folderURL) {
            return matcher.overrideRule(for: folderURL.lastPathComponent, override: override)
        }
        let seed = applicationStore.rerollSeed(for: folderURL)
        return matcher.match(folderName: folderURL.lastPathComponent, variantSeed: seed)
    }

    private func availableSymbols(for rule: IconRule) -> [String] {
        let defaults = [
            "folder.fill.badge.gearshape", "sparkles", "star.fill", "heart.fill", "tray.fill",
            "briefcase.fill", "terminal.fill", "hammer.fill", "paintpalette.fill", "photo.fill",
            "gamecontroller.fill", "trophy.fill", "books.vertical.fill", "graduationcap.fill",
            "house.fill", "person.2.fill", "person.3.fill", "film.fill", "music.note",
            "calendar", "bag.fill", "car.fill", "doc.text.fill", "archivebox.fill"
        ]
        var seen = Set<String>()
        return (rule.availableSymbolNames + defaults).filter { seen.insert($0).inserted }
    }
}

final class SettingsWindowController: NSWindowController {
    private var preferences: AppPreferences
    private let onSave: (AppPreferences) -> Void

    private let enabledButton = NSButton(checkboxWithTitle: "Automatically icon new and renamed folders", target: nil, action: nil)
    private let keepIconViewButton = NSButton(checkboxWithTitle: "Keep watched folders in icon view", target: nil, action: nil)
    private let launchAtLoginButton = NSButton(checkboxWithTitle: "Launch at login", target: nil, action: nil)
    private let watchedFoldersView = NSTextView()

    init(preferences: AppPreferences, onSave: @escaping (AppPreferences) -> Void) {
        self.preferences = preferences
        self.onSave = onSave

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 360),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Open Folder Icons Settings"
        window.center()
        super.init(window: window)
        buildContent()
    }

    required init?(coder: NSCoder) {
        nil
    }

    private func buildContent() {
        guard let contentView = window?.contentView else { return }

        let title = NSTextField(labelWithString: "Watched folders")
        title.font = .boldSystemFont(ofSize: 16)

        enabledButton.state = preferences.isAutoApplyEnabled ? .on : .off
        keepIconViewButton.state = preferences.keepsWatchedFoldersInIconView ? .on : .off
        launchAtLoginButton.state = preferences.launchesAtLogin ? .on : .off

        watchedFoldersView.string = preferences.watchedFolderPaths.joined(separator: "\n")
        watchedFoldersView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        watchedFoldersView.isRichText = false

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.documentView = watchedFoldersView

        let addButton = NSButton(title: "Add Folder...", target: self, action: #selector(addFolder))
        let saveButton = NSButton(title: "Save", target: self, action: #selector(save))
        saveButton.keyEquivalent = "\r"

        let buttonRow = NSStackView(views: [addButton, saveButton])
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 8
        buttonRow.alignment = .trailing

        let stack = NSStackView(views: [title, enabledButton, keepIconViewButton, launchAtLoginButton, scrollView, buttonRow])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20),
            scrollView.heightAnchor.constraint(greaterThanOrEqualToConstant: 220)
        ])
    }

    @objc private func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            let existing = Set(linesFromTextView())
            let added = panel.urls.map(\.path).filter { !existing.contains($0) }
            watchedFoldersView.string = (linesFromTextView() + added).joined(separator: "\n")
        }
    }

    @objc private func save() {
        preferences.isAutoApplyEnabled = enabledButton.state == .on
        preferences.keepsWatchedFoldersInIconView = keepIconViewButton.state == .on
        preferences.launchesAtLogin = launchAtLoginButton.state == .on
        preferences.watchedFolderPaths = linesFromTextView()
        onSave(preferences)
        window?.close()
    }

    private func linesFromTextView() -> [String] {
        watchedFoldersView.string
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

final class PreviewWindowController: NSWindowController {
    private let renderer: FolderIconRenderer
    private let gridView = NSGridView()
    private let scrollView = NSScrollView()

    init(names: [String], matcher: FolderNameMatcher, renderer: FolderIconRenderer) {
        self.renderer = renderer
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 520),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Icon Preview"
        window.center()
        super.init(window: window)
        buildContent()
        update(names: names, matcher: matcher)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func update(names: [String], matcher: FolderNameMatcher) {
        gridView.removeFromSuperview()
        let newGrid = Self.makeGrid(names: names, matcher: matcher, renderer: renderer)
        newGrid.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = newGrid

        NSLayoutConstraint.activate([
            newGrid.leadingAnchor.constraint(equalTo: scrollView.contentView.leadingAnchor, constant: 16),
            newGrid.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor, constant: 16),
            newGrid.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.contentView.trailingAnchor, constant: -16)
        ])
    }

    private func buildContent() {
        guard let contentView = window?.contentView else { return }
        scrollView.hasVerticalScroller = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: contentView.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])
    }

    private static func makeGrid(names: [String], matcher: FolderNameMatcher, renderer: FolderIconRenderer) -> NSGridView {
        let columns = 5
        let rows = names.chunked(into: columns).map { rowNames in
            rowNames.map { name in
                previewCell(name: name, matcher: matcher, renderer: renderer)
            } + Array(repeating: NSView(), count: max(0, columns - rowNames.count))
        }

        let grid = NSGridView(views: rows)
        grid.columnSpacing = 18
        grid.rowSpacing = 18
        grid.xPlacement = .center
        grid.yPlacement = .top
        return grid
    }

    private static func previewCell(name: String, matcher: FolderNameMatcher, renderer: FolderIconRenderer) -> NSView {
        let rule = matcher.match(folderName: name)
        let imageView = NSImageView(image: renderer.render(rule: rule))
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.translatesAutoresizingMaskIntoConstraints = false

        let label = NSTextField(labelWithString: name)
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail

        let stack = NSStackView(views: [imageView, label])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 6

        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalToConstant: 96),
            imageView.heightAnchor.constraint(equalToConstant: 96),
            stack.widthAnchor.constraint(equalToConstant: 120)
        ])

        return stack
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
withExtendedLifetime(delegate) {
    app.run()
}
