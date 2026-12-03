import Foundation

/// The outcome of applying the rules to a URL; `rule` is nil for the fallback.
public struct Decision: Equatable, Sendable {
    public let target: Target
    public let rule: Rule?
}

/// First matching rule wins; otherwise the fallback.
public func route(_ url: URL, config: Config) -> Decision {
    if let rule = config.rules.first(where: { matches(pattern: $0.match, url: url) }) {
        return Decision(target: rule.target, rule: rule)
    }
    return Decision(target: config.fallback, rule: nil)
}
