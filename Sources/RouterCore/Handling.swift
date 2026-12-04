import Foundation

/// Why a target was chosen, for the log.
public enum Origin: Equatable, Sendable {
    case rule(String)
    case fallback
    case picker
}

public enum Action: Equatable, Sendable {
    case open(Target, via: Origin)
    /// Hand the URL to Safari as is. `reason` is shown to the user; empty
    /// means there is nothing worth telling.
    case plain(reason: String)
}

/// Whether the URL is one Safari opens in a window of its own: a web page or a
/// local file. Anything else (mail, other apps) is passed on untouched.
public func isRoutable(_ url: URL) -> Bool {
    ["http", "https", "file"].contains(url.scheme?.lowercased() ?? "")
}

/// Decides what to do with a URL. `override` is the picker's choice and wins
/// over the rules; `profiles` are the ones Safari currently has.
public func decide(
    url: URL, config: Result<Config, ConfigError>, profiles: [String], override: Target?
) -> Action {
    guard isRoutable(url) else { return .plain(reason: "") }

    let target: Target
    let origin: Origin
    if let override {
        target = override
        origin = .picker
    } else {
        switch config {
        case .failure(.missing(let path)):
            return .plain(reason: "No rules file at \(path).")
        case .failure(.invalid(let reason)):
            return .plain(reason: "The rules file is invalid: \(reason).")
        case .success(let config):
            let decision = route(url, config: config)
            target = decision.target
            origin = decision.rule.map { .rule($0.match) } ?? .fallback
        }
    }

    if case .profile(let name) = target, !profiles.contains(name) {
        return .plain(reason: "Safari has no profile named \"\(name)\".")
    }
    return .open(target, via: origin)
}
