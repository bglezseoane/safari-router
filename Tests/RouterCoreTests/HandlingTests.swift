import Foundation
import Testing

@testable import RouterCore

private let profiles = ["Personal", "Side", "School"]
private let config = Config(
    fallback: .profile("Personal"),
    rules: [
        Rule(match: "*.school.edu", target: .profile("School")),
        Rule(match: "*.gone.com", target: .profile("Deleted")),
        Rule(match: "*.banco.es", target: .privateWindow),
    ]
)
private func url(_ s: String) -> URL { URL(string: s)! }

private func plainReason(_ action: Action) -> String? {
    if case .plain(let reason) = action { return reason }
    return nil
}

@Test func ruleTargetOpens() {
    let action = decide(
        url: url("https://www.school.edu"), config: .success(config), profiles: profiles,
        override: nil)
    #expect(action == .open(.profile("School"), via: .rule("*.school.edu")))
}

@Test func unmatchedOpensFallback() {
    let action = decide(
        url: url("https://example.com"), config: .success(config), profiles: profiles,
        override: nil)
    #expect(action == .open(.profile("Personal"), via: .fallback))
}

@Test func overrideWinsOverRule() {
    let action = decide(
        url: url("https://www.school.edu"), config: .success(config), profiles: profiles,
        override: .privateWindow)
    #expect(action == .open(.privateWindow, via: .picker))
}

@Test func overrideWorksWithoutConfig() {
    let action = decide(
        url: url("https://example.com"), config: .failure(.missing(path: "/x/rules.json")),
        profiles: profiles, override: .profile("Side"))
    #expect(action == .open(.profile("Side"), via: .picker))
}

@Test func unknownProfileFallsBackToPlain() throws {
    let action = decide(
        url: url("https://a.gone.com"), config: .success(config), profiles: profiles,
        override: nil)
    #expect(try #require(plainReason(action)).contains("Deleted"))
}

@Test func unknownFallbackProfileFallsBackToPlain() throws {
    let stale = Config(fallback: .profile("Old"))
    let action = decide(
        url: url("https://example.com"), config: .success(stale), profiles: profiles,
        override: nil)
    #expect(try #require(plainReason(action)).contains("Old"))
}

@Test func missingConfigIsPlainWithPath() throws {
    let action = decide(
        url: url("https://example.com"), config: .failure(.missing(path: "/x/rules.json")),
        profiles: profiles, override: nil)
    #expect(try #require(plainReason(action)).contains("/x/rules.json"))
}

@Test func invalidConfigIsPlainWithReason() throws {
    let action = decide(
        url: url("https://example.com"),
        config: .failure(.invalid(reason: "missing key \"fallback\"")), profiles: profiles,
        override: nil)
    #expect(try #require(plainReason(action)).contains("fallback"))
}

/// Opened plainly, a local file lands in whatever Safari window is in front,
/// a private or another profile's one included, so it goes to the fallback.
@Test func fileURLOpensFallback() {
    let action = decide(
        url: url("file:///tmp/a.html"), config: .success(config), profiles: profiles,
        override: nil)
    #expect(action == .open(.profile("Personal"), via: .fallback))
}

@Test func fileURLHonoursPicker() {
    let action = decide(
        url: url("file:///tmp/a.html"), config: .success(config), profiles: profiles,
        override: .privateWindow)
    #expect(action == .open(.privateWindow, via: .picker))
}

@Test func otherSchemesArePlainSilently() {
    for address in ["mailto:a@example.com", "ftp://example.com/a"] {
        let action = decide(
            url: url(address), config: .success(config), profiles: profiles, override: nil)
        #expect(action == .plain(reason: ""))
    }
}

@Test func routableSchemes() {
    #expect(isRoutable(url("HTTPS://example.com")))
    #expect(isRoutable(url("file:///tmp/a.html")))
    #expect(!isRoutable(url("mailto:a@example.com")))
}

@Test func privateNeedsNoProfileLookup() {
    let action = decide(
        url: url("https://www.banco.es"), config: .success(config), profiles: [], override: nil)
    #expect(action == .open(.privateWindow, via: .rule("*.banco.es")))
}
