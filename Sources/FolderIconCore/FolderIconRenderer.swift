import AppKit
import Foundation

public struct FolderIconRenderer: Sendable {
    public let size: CGFloat

    public init(size: CGFloat = 512) {
        self.size = size
    }

    public func render(rule: IconRule) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        defer { image.unlockFocus() }

        NSGraphicsContext.current?.imageInterpolation = .high
        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: size, height: size).fill()

        drawFolder(color: rule.nsColor)
        drawOverlay(symbolName: rule.symbolName, color: rule.nsColor)

        return image
    }

    private func drawFolder(color: NSColor) {
        let bodyRect = NSRect(x: size * 0.08, y: size * 0.12, width: size * 0.84, height: size * 0.66)
        let tabRect = NSRect(x: size * 0.12, y: size * 0.68, width: size * 0.32, height: size * 0.16)
        let radius = size * 0.055

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowOffset = NSSize(width: 0, height: -size * 0.018)
        shadow.shadowBlurRadius = size * 0.035
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
        shadow.set()

        let tab = NSBezierPath(roundedRect: tabRect, xRadius: radius, yRadius: radius)
        color.highlighted(blend: 0.18).setFill()
        tab.fill()

        let body = NSBezierPath(roundedRect: bodyRect, xRadius: radius, yRadius: radius)
        color.setFill()
        body.fill()
        NSGraphicsContext.restoreGraphicsState()

        let shine = NSGradient(
            colors: [
                NSColor.white.withAlphaComponent(0.24),
                NSColor.white.withAlphaComponent(0.02)
            ]
        )
        shine?.draw(in: body, angle: 90)
    }

    private func drawOverlay(symbolName: String, color: NSColor) {
        let symbol = NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: nil
        ) ?? NSImage(systemSymbolName: IconRule.fallback.symbolName, accessibilityDescription: nil)

        guard let symbol else { return }

        let badgeSize = size * 0.43
        let badgeRect = NSRect(
            x: (size - badgeSize) / 2,
            y: size * 0.245,
            width: badgeSize,
            height: badgeSize
        )
        NSColor.black.withAlphaComponent(0.18).setFill()
        NSBezierPath(ovalIn: badgeRect).fill()
        color.shadowed(blend: 0.22).setStroke()
        let ring = NSBezierPath(ovalIn: badgeRect.insetBy(dx: size * 0.014, dy: size * 0.014))
        ring.lineWidth = size * 0.014
        ring.stroke()

        let overlaySize = size * 0.27
        let symbolBounds = NSRect(
            x: (size - overlaySize) / 2,
            y: size * 0.325,
            width: overlaySize,
            height: overlaySize
        )

        let configuredSymbol = symbol.withSymbolConfiguration(
            NSImage.SymbolConfiguration(pointSize: overlaySize * 0.82, weight: .bold)
        ) ?? symbol

        configuredSymbol.draw(
            in: configuredSymbol.size.aspectFit(in: symbolBounds),
            from: .zero,
            operation: .sourceOver,
            fraction: 1.0,
            respectFlipped: true,
            hints: nil
        )
    }
}

private extension NSSize {
    func aspectFit(in rect: NSRect) -> NSRect {
        guard width > 0, height > 0 else { return rect }
        let scale = min(rect.width / width, rect.height / height)
        let fittedSize = NSSize(width: width * scale, height: height * scale)
        return NSRect(
            x: rect.midX - fittedSize.width / 2,
            y: rect.midY - fittedSize.height / 2,
            width: fittedSize.width,
            height: fittedSize.height
        )
    }
}

private extension NSColor {
    func highlighted(blend fraction: CGFloat) -> NSColor {
        blended(withFraction: fraction, of: .white) ?? self
    }

    func shadowed(blend fraction: CGFloat) -> NSColor {
        blended(withFraction: fraction, of: .black) ?? self
    }
}
