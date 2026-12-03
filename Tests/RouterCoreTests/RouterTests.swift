import Foundation
import Testing

@testable import RouterCore

private let config = Config(
    fallback: .profile("Personal"),
    rules: [
        Rule(match: "github.com/acme-*/*", target: .profile("School")),
        Rule(match: "github.com", target: .profile("Work")),
        Rule(match: "*.banco.es", target: .privateWindow),
    ]
)

@Test func firstMatchWins() {
    let decision = route(URL(string: "https://github.com/acme-aa/repo")!, config: config)
    #expect(decision.target == .profile("School"))
    #expect(decision.rule == config.rules[0])
}

@Test func laterRuleUsedWhenEarlierDoesNotMatch() {
    let decision = route(URL(string: "https://github.com/other/repo")!, config: config)
    #expect(decision.target == .profile("Work"))
}

@Test func noMatchUsesFallback() {
    let decision = route(URL(string: "https://example.com")!, config: config)
    #expect(decision.target == .profile("Personal"))
    #expect(decision.rule == nil)
}

@Test func privateTargetRouted() {
    let decision = route(URL(string: "https://www.banco.es/login")!, config: config)
    #expect(decision.target == .privateWindow)
}
