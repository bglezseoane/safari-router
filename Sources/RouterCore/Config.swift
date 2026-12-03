import Foundation

/// Where a URL should be opened.
public enum Target: Equatable, Sendable {
    case profile(String)
    case privateWindow

    /// The word that selects the private window in the rules file.
    public static let privateKeyword = "private"

    init(configValue: String) {
        self = configValue == Target.privateKeyword ? .privateWindow : .profile(configValue)
    }
}

public enum Modifier: String, Codable, Sendable {
    case option, shift, control, command, function
}

public struct Rule: Equatable, Sendable {
    public let match: String
    public let target: Target

    public init(match: String, target: Target) {
        self.match = match
        self.target = target
    }
}

public enum ConfigError: Error, Equatable {
    case missing(path: String)
    case invalid(reason: String)
}

public struct Config: Equatable, Sendable {
    public let fallback: Target
    public let pickerModifier: Modifier
    public let rules: [Rule]

    public init(fallback: Target, pickerModifier: Modifier = .option, rules: [Rule] = []) {
        self.fallback = fallback
        self.pickerModifier = pickerModifier
        self.rules = rules
    }

    public static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/safari-router/rules.json")

    private struct File: Decodable {
        struct RuleEntry: Decodable {
            let match: String
            let target: String
        }
        let fallback: String
        let pickerModifier: Modifier?
        let rules: [RuleEntry]?
    }

    public static func load(from url: URL) throws -> Config {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw ConfigError.missing(path: url.path)
        }
        do {
            let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
            return Config(
                fallback: Target(configValue: file.fallback),
                pickerModifier: file.pickerModifier ?? .option,
                rules: (file.rules ?? []).map {
                    Rule(match: $0.match, target: Target(configValue: $0.target))
                }
            )
        } catch {
            throw ConfigError.invalid(reason: describe(error))
        }
    }

    private static func describe(_ error: Error) -> String {
        guard let decoding = error as? DecodingError else { return error.localizedDescription }
        switch decoding {
        case .keyNotFound(let key, _):
            return "missing key \"\(key.stringValue)\""
        case .typeMismatch(_, let context), .valueNotFound(_, let context),
            .dataCorrupted(let context):
            let path = context.codingPath.map(\.stringValue).joined(separator: ".")
            return path.isEmpty ? context.debugDescription : "\(path): \(context.debugDescription)"
        @unknown default:
            return decoding.localizedDescription
        }
    }
}
