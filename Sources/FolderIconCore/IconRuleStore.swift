import Foundation

public enum IconRuleStoreError: Error, LocalizedError {
    case missingBundledRules

    public var errorDescription: String? {
        switch self {
        case .missingBundledRules:
            "Bundled icon-rules.json could not be found."
        }
    }
}

public struct IconRuleStore: Sendable {
    public init() {}

    public func loadBundledRules() throws -> [IconRule] {
        guard let url = Bundle.module.url(forResource: "icon-rules", withExtension: "json") else {
            throw IconRuleStoreError.missingBundledRules
        }
        return try loadRules(from: url)
    }

    public func loadRules(from url: URL) throws -> [IconRule] {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode([IconRule].self, from: data)
    }
}
