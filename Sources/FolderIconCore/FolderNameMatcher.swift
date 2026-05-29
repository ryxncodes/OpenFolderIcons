import Foundation

public struct FolderNameMatcher: Sendable {
    public let rules: [IconRule]
    private let normalizedRules: [(rule: IconRule, keywords: [String])]

    public init(rules: [IconRule]) {
        self.rules = rules
        self.normalizedRules = rules.map { rule in
            (rule, rule.keywords.map(Self.normalize))
        }
    }

    public func match(folderName: String, variantSeed: Int = 0) -> IconRule {
        let normalizedName = Self.normalize(folderName)
        let tokens = Set(normalizedName.split { !$0.isLetter && !$0.isNumber }.map(String.init))

        for entry in normalizedRules {
            if entry.keywords.contains(where: { keyword in
                tokens.contains(keyword) || normalizedName.contains(keyword)
            }) {
                return variedRule(from: entry.rule, folderName: folderName, variantSeed: variantSeed)
            }
        }

        return variedFallback(folderName: folderName, variantSeed: variantSeed)
    }

    public func overrideRule(for folderName: String, override: FolderIconOverride) -> IconRule {
        IconRule(
            id: "manual",
            displayName: "Manual",
            keywords: [],
            color: override.color,
            symbolName: override.symbolName,
            variantKey: folderName
        )
    }

    static func normalize(_ value: String) -> String {
        value
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func variedRule(from rule: IconRule, folderName: String, variantSeed: Int) -> IconRule {
        let symbols = rule.availableSymbolNames
        let colors = rule.availableColors
        let colorHash = Self.stableHash("color|\(rule.id)|\(folderName)|\(variantSeed)")
        let symbolHash = Self.stableHash("symbol|\(folderName)|\(rule.id)|\(variantSeed)")
        return IconRule(
            id: rule.id,
            displayName: rule.displayName,
            keywords: rule.keywords,
            color: colors[Int(colorHash % UInt64(colors.count))],
            symbolName: symbols[Int(symbolHash % UInt64(symbols.count))],
            colors: rule.colors,
            symbolNames: rule.symbolNames,
            variantKey: "\(folderName)|\(variantSeed)"
        )
    }

    private func variedFallback(folderName: String, variantSeed: Int) -> IconRule {
        let colorHash = Self.stableHash("fallback-color|\(folderName)|\(variantSeed)")
        let symbolHash = Self.stableHash("fallback-symbol|\(folderName)|\(variantSeed)")
        return IconRule(
            id: IconRule.fallback.id,
            displayName: IconRule.fallback.displayName,
            keywords: [],
            color: Self.palette[Int(colorHash % UInt64(Self.palette.count))],
            symbolName: Self.fallbackSymbols[Int(symbolHash % UInt64(Self.fallbackSymbols.count))],
            variantKey: "\(folderName)|\(variantSeed)"
        )
    }

    private static func stableHash(_ value: String) -> UInt64 {
        value.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { hash, byte in
            (hash ^ UInt64(byte)) &* 1_099_511_628_211
        }
    }

    private static let palette = [
        "#E84855", "#FF7A59", "#F2B84B", "#8AC926", "#28A745", "#00A896",
        "#14B8A6", "#00A7E1", "#37A2FF", "#4F7DFF", "#6D7BFF", "#7C3AED",
        "#B86BFF", "#D946EF", "#FF5C8A", "#E76F51", "#2A9D8F", "#4D908E",
        "#577590", "#8C9AA6", "#A06C48", "#C77DFF", "#4361EE", "#06D6A0"
    ]

    private static let fallbackSymbols = [
        "sparkles", "star.fill", "folder.fill.badge.gearshape", "paperplane.fill", "pin.fill",
        "flag.fill", "tag.fill", "bookmark.fill", "tray.fill", "cube.fill", "square.grid.2x2.fill",
        "circle.hexagongrid.fill", "bolt.fill", "lightbulb.fill", "magnifyingglass", "person.2.fill",
        "calendar", "map.fill", "globe.americas.fill", "building.2.fill", "gamecontroller.fill",
        "gift.fill", "heart.fill", "target", "scope", "wrench.and.screwdriver.fill"
    ]
}
