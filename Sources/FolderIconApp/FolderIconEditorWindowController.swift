import AppKit
import FolderIconCore

final class FolderIconEditorWindowController: NSWindowController {
    private let folderURL: URL
    private let renderer: FolderIconRenderer
    private let availableSymbols: [String]
    private let onApply: (URL, FolderIconOverride) -> Void
    private let onReset: (URL) -> Void

    private var selectedColor: NSColor
    private var selectedSymbolName: String
    private var swatchButtons: [NSButton] = []
    private var symbolButtons: [NSButton] = []
    private var symbolScrollView: NSScrollView?

    private let previewImageView = NSImageView()
    private let colorWell = NSColorWell()
    private let selectedSymbolLabel = NSTextField(labelWithString: "")

    init(
        folderURL: URL,
        initialRule: IconRule,
        availableSymbols: [String],
        renderer: FolderIconRenderer,
        onApply: @escaping (URL, FolderIconOverride) -> Void,
        onReset: @escaping (URL) -> Void
    ) {
        self.folderURL = folderURL
        self.renderer = renderer
        self.availableSymbols = availableSymbols
        self.onApply = onApply
        self.onReset = onReset
        self.selectedColor = initialRule.nsColor
        self.selectedSymbolName = initialRule.symbolName

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 675),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Edit Folder Icon"
        window.center()
        super.init(window: window)
        buildContent()
        updateSelectionState()
        updatePreview()
    }

    required init?(coder: NSCoder) {
        nil
    }

    private func buildContent() {
        guard let contentView = window?.contentView else { return }

        let title = NSTextField(labelWithString: folderURL.lastPathComponent)
        title.font = .boldSystemFont(ofSize: 20)
        title.alignment = .center
        title.lineBreakMode = .byTruncatingMiddle
        title.maximumNumberOfLines = 1
        title.translatesAutoresizingMaskIntoConstraints = false

        previewImageView.imageScaling = .scaleProportionallyUpOrDown
        previewImageView.translatesAutoresizingMaskIntoConstraints = false

        let colorLabel = sectionLabel("Color")
        let swatchGrid = makeSwatchGrid()

        colorWell.color = selectedColor
        colorWell.target = self
        colorWell.action = #selector(colorWellChanged)
        colorWell.translatesAutoresizingMaskIntoConstraints = false

        let symbolLabel = sectionLabel("Symbol")
        selectedSymbolLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        selectedSymbolLabel.textColor = .secondaryLabelColor
        selectedSymbolLabel.alignment = .center
        selectedSymbolLabel.translatesAutoresizingMaskIntoConstraints = false

        let symbolGrid = makeSymbolGrid()
        let symbolScrollView = NSScrollView()
        symbolScrollView.documentView = symbolGrid
        symbolScrollView.hasVerticalScroller = true
        symbolScrollView.drawsBackground = false
        symbolScrollView.borderType = .noBorder
        symbolScrollView.translatesAutoresizingMaskIntoConstraints = false
        self.symbolScrollView = symbolScrollView

        let applyButton = NSButton(title: "Apply", target: self, action: #selector(apply))
        applyButton.keyEquivalent = "\r"
        applyButton.bezelStyle = .rounded
        applyButton.controlSize = .large

        let resetButton = NSButton(title: "Reset to Automatic", target: self, action: #selector(reset))
        resetButton.bezelStyle = .rounded
        resetButton.controlSize = .large

        let buttonRow = NSStackView(views: [resetButton, applyButton])
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 10
        buttonRow.alignment = .centerY

        let stack = NSStackView(views: [
            title,
            previewImageView,
            colorLabel,
            swatchGrid,
            colorWell,
            symbolLabel,
            selectedSymbolLabel,
            symbolScrollView,
            buttonRow
        ])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            title.widthAnchor.constraint(equalToConstant: 420),
            previewImageView.widthAnchor.constraint(equalToConstant: 150),
            previewImageView.heightAnchor.constraint(equalToConstant: 150),
            colorWell.widthAnchor.constraint(equalToConstant: 54),
            colorWell.heightAnchor.constraint(equalToConstant: 32),
            swatchGrid.widthAnchor.constraint(equalToConstant: 432),
            symbolScrollView.widthAnchor.constraint(equalToConstant: 432),
            symbolScrollView.heightAnchor.constraint(equalToConstant: 176),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -24),
            stack.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -24)
        ])

        DispatchQueue.main.async { [weak self] in
            self?.scrollSymbolsToTop()
        }
    }

    private func sectionLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .boldSystemFont(ofSize: 15)
        label.alignment = .center
        return label
    }

    private func makeSwatchGrid() -> NSStackView {
        let rows = Self.swatches.chunked(into: 8).map { hexValues in
            let buttons = hexValues.map { hex in
                let color = NSColor(hex: hex) ?? .systemBlue
                let button = NSButton(title: "", target: self, action: #selector(swatchSelected(_:)))
                button.bezelStyle = .regularSquare
                button.isBordered = false
                button.wantsLayer = true
                button.layer?.backgroundColor = color.cgColor
                button.layer?.cornerRadius = 7
                button.layer?.borderColor = NSColor.black.withAlphaComponent(0.2).cgColor
                button.layer?.borderWidth = 1
                button.identifier = NSUserInterfaceItemIdentifier(hex)
                button.toolTip = hex
                button.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    button.widthAnchor.constraint(equalToConstant: 45),
                    button.heightAnchor.constraint(equalToConstant: 34)
                ])
                swatchButtons.append(button)
                return button
            }
            let row = NSStackView(views: buttons)
            row.orientation = .horizontal
            row.alignment = .centerY
            row.distribution = .fillEqually
            row.spacing = 8
            return row
        }

        let grid = NSStackView(views: rows)
        grid.orientation = .vertical
        grid.alignment = .centerX
        grid.edgeInsets = NSEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        grid.spacing = 8
        grid.translatesAutoresizingMaskIntoConstraints = false
        return grid
    }

    private func makeSymbolGrid() -> NSStackView {
        let rows = availableSymbols.chunked(into: 8).map { symbols in
            let buttons = symbols.map { symbolName in
                let button = NSButton(title: "", target: self, action: #selector(symbolSelected(_:)))
                button.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
                button.imagePosition = .imageOnly
                button.imageScaling = .scaleProportionallyDown
                button.contentTintColor = .labelColor
                button.bezelStyle = .regularSquare
                button.isBordered = false
                button.wantsLayer = true
                button.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
                button.layer?.cornerRadius = 8
                button.layer?.borderColor = NSColor.separatorColor.cgColor
                button.layer?.borderWidth = 1
                button.identifier = NSUserInterfaceItemIdentifier(symbolName)
                button.toolTip = Self.readableSymbolName(symbolName)
                button.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    button.widthAnchor.constraint(equalToConstant: 45),
                    button.heightAnchor.constraint(equalToConstant: 40)
                ])
                symbolButtons.append(button)
                return button
            }
            let row = NSStackView(views: buttons)
            row.orientation = .horizontal
            row.alignment = .centerY
            row.distribution = .fillEqually
            row.spacing = 8
            return row
        }

        let grid = NSStackView(views: rows)
        grid.orientation = .vertical
        grid.alignment = .centerX
        grid.edgeInsets = NSEdgeInsets(top: 12, left: 0, bottom: 12, right: 0)
        grid.spacing = 8
        grid.translatesAutoresizingMaskIntoConstraints = false
        return grid
    }

    @objc private func swatchSelected(_ sender: NSButton) {
        guard let value = sender.identifier?.rawValue,
              let color = NSColor(hex: value) else { return }
        selectedColor = color
        colorWell.color = color
        updateSelectionState()
        updatePreview()
    }

    @objc private func colorWellChanged() {
        selectedColor = colorWell.color
        updateSelectionState()
        updatePreview()
    }

    @objc private func symbolSelected(_ sender: NSButton) {
        guard let symbolName = sender.identifier?.rawValue else { return }
        selectedSymbolName = symbolName
        updateSelectionState()
        updatePreview()
    }

    @objc private func apply() {
        onApply(folderURL, FolderIconOverride(color: selectedColor.hexString, symbolName: selectedSymbolName))
        window?.close()
    }

    @objc private func reset() {
        onReset(folderURL)
        window?.close()
    }

    private func updatePreview() {
        let rule = IconRule(
            id: "manual-preview",
            displayName: "Manual Preview",
            keywords: [],
            color: selectedColor.hexString,
            symbolName: selectedSymbolName
        )
        previewImageView.image = renderer.render(rule: rule)
    }

    private func updateSelectionState() {
        let selectedHex = selectedColor.hexString
        selectedSymbolLabel.stringValue = Self.readableSymbolName(selectedSymbolName)

        for button in swatchButtons {
            let isSelected = button.identifier?.rawValue.caseInsensitiveCompare(selectedHex) == .orderedSame
            button.layer?.borderColor = (isSelected ? NSColor.controlAccentColor : NSColor.black.withAlphaComponent(0.2)).cgColor
            button.layer?.borderWidth = isSelected ? 3 : 1
        }

        for button in symbolButtons {
            let isSelected = button.identifier?.rawValue == selectedSymbolName
            button.layer?.backgroundColor = (isSelected ? NSColor.controlAccentColor.withAlphaComponent(0.2) : NSColor.controlBackgroundColor).cgColor
            button.layer?.borderColor = (isSelected ? NSColor.controlAccentColor : NSColor.separatorColor).cgColor
            button.layer?.borderWidth = isSelected ? 2 : 1
        }
    }

    private func scrollSymbolsToTop() {
        guard let scrollView = symbolScrollView,
              let documentView = scrollView.documentView else { return }
        let top = max(0, documentView.bounds.height - scrollView.contentView.bounds.height)
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: top))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    private static func readableSymbolName(_ symbolName: String) -> String {
        symbolName
            .split(separator: ".")
            .filter { $0 != "fill" }
            .flatMap { $0.split(separator: "-") }
            .map { word in
                let lower = word.lowercased()
                return lower.prefix(1).uppercased() + lower.dropFirst()
            }
            .joined(separator: " ")
            .replacingOccurrences(of: "And", with: "and")
            .replacingOccurrences(of: "2", with: "Two")
            .replacingOccurrences(of: "3", with: "Three")
    }

    private static let swatches = [
        "#2DD4BF", "#22C55E", "#84CC16", "#FACC15", "#F59E0B", "#F97316", "#FB7185", "#F472B6",
        "#E84855", "#C084FC", "#A78BFA", "#8B5CF6", "#60A5FA", "#38BDF8", "#94A3B8", "#64748B",
        "#A06C48", "#E76F51", "#4D908E", "#34D399", "#06D6A0", "#FF5C8A", "#7C3AED", "#4361EE"
    ]
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
