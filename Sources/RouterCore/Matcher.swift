import Foundation

/// Whether `url` matches a rule pattern.
///
/// Matching is case-insensitive and anchored at both ends; `*` matches any run
/// of characters, `/` included. A pattern without `/` is compared with the
/// host, one with `/` with host plus path (no scheme, port, query or
/// fragment). A leading `*.` also accepts the bare domain.
public func matches(pattern: String, url: URL) -> Bool {
    guard !pattern.isEmpty, let host = url.host(percentEncoded: false), !host.isEmpty else {
        return false
    }
    let pattern = pattern.lowercased()
    var subject = host.lowercased()
    if pattern.contains("/") {
        let path = url.path(percentEncoded: true).lowercased()
        subject += path.isEmpty ? "/" : path
    }
    if glob(Array(pattern), Array(subject)) { return true }
    return pattern.hasPrefix("*.") && glob(Array(pattern.dropFirst(2)), Array(subject))
}

/// Anchored wildcard match where `*` is the only special character.
private func glob(_ pattern: [Character], _ text: [Character]) -> Bool {
    var p = 0
    var t = 0
    var star: Int?
    var resume = 0
    while t < text.count {
        if p < pattern.count, pattern[p] == "*" {
            star = p
            resume = t
            p += 1
        } else if p < pattern.count, pattern[p] == text[t] {
            p += 1
            t += 1
        } else if let star {
            p = star + 1
            resume += 1
            t = resume
        } else {
            return false
        }
    }
    return pattern[p...].allSatisfy { $0 == "*" }
}
