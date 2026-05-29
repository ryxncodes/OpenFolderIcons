import AppKit
import Foundation

public struct IconRule: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let displayName: String
    public let keywords: [String]
    public let color: String
    public let symbolName: String
    public let colors: [String]
    public let symbolNames: [String]
    public let variantKey: String

    enum CodingKeys: String, CodingKey {
        case id
        case displayName
        case keywords
        case color
        case symbolName
        case colors
        case symbolNames
        case variantKey
    }

    public init(
        id: String,
        displayName: String,
        keywords: [String],
        color: String,
        symbolName: String,
        colors: [String] = [],
        symbolNames: [String] = [],
        variantKey: String = ""
    ) {
        self.id = id
        self.displayName = displayName
        self.keywords = keywords
        self.color = color
        self.symbolName = symbolName
        self.colors = colors
        self.symbolNames = symbolNames
        self.variantKey = variantKey
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        displayName = try container.decode(String.self, forKey: .displayName)
        keywords = try container.decode([String].self, forKey: .keywords)
        color = try container.decode(String.self, forKey: .color)
        symbolName = try container.decode(String.self, forKey: .symbolName)
        colors = try container.decodeIfPresent([String].self, forKey: .colors) ?? []
        symbolNames = try container.decodeIfPresent([String].self, forKey: .symbolNames) ?? []
        variantKey = try container.decodeIfPresent(String.self, forKey: .variantKey) ?? ""
    }
}

public extension IconRule {
    static let fallback = IconRule(
        id: "default",
        displayName: "Default",
        keywords: [],
        color: "#667085",
        symbolName: "sparkles"
    )

    var nsColor: NSColor {
        NSColor(hex: color) ?? NSColor.systemBlue
    }

    var signature: String {
        "\(id)|\(color)|\(symbolName)|\(variantKey)"
    }

    var availableColors: [String] {
        colors.isEmpty ? [color] : colors
    }

    var availableSymbolNames: [String] {
        symbolNames.isEmpty ? [symbolName] : symbolNames
    }
}

public extension NSColor {
    convenience init?(hex: String) {
        let value = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard value.count == 6, let number = Int(value, radix: 16) else {
            return nil
        }

        let red = CGFloat((number >> 16) & 0xFF) / 255.0
        let green = CGFloat((number >> 8) & 0xFF) / 255.0
        let blue = CGFloat(number & 0xFF) / 255.0
        self.init(srgbRed: red, green: green, blue: blue, alpha: 1.0)
    }

    var hexString: String {
        let converted = usingColorSpace(.sRGB) ?? self
        let red = max(0, min(255, Int(round(converted.redComponent * 255))))
        let green = max(0, min(255, Int(round(converted.greenComponent * 255))))
        let blue = max(0, min(255, Int(round(converted.blueComponent * 255))))
        return String(format: "#%02X%02X%02X", red, green, blue)
    }
}
