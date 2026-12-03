import Foundation
import Testing

@testable import RouterCore

private func writeTemp(_ json: String) throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("safari-router-\(UUID().uuidString).json")
    try json.write(to: url, atomically: true, encoding: .utf8)
    return url
}

private func expectInvalid(_ json: String) throws {
    let url = try writeTemp(json)
    do {
        _ = try Config.load(from: url)
        Issue.record("expected ConfigError.invalid")
    } catch let error as ConfigError {
        guard case .invalid = error else {
            Issue.record("expected .invalid, got \(error)")
            return
        }
    }
}

@Test func loadsSpecExample() throws {
    let url = try writeTemp(
        """
        {
          "fallback": "Personal",
          "pickerModifier": "option",
          "rules": [
            { "match": "*.acme.com", "target": "Work" },
            { "match": "github.com/acme-*/*", "target": "School" },
            { "match": "*.bancoejemplo.es", "target": "private" }
          ]
        }
        """)
    let config = try Config.load(from: url)
    #expect(config.fallback == .profile("Personal"))
    #expect(config.pickerModifier == .option)
    #expect(config.rules.count == 3)
    #expect(config.rules[0] == Rule(match: "*.acme.com", target: .profile("Work")))
    #expect(config.rules[2].target == .privateWindow)
}

@Test func defaultsWhenKeysAbsent() throws {
    let config = try Config.load(from: writeTemp(#"{"fallback":"Personal"}"#))
    #expect(config.pickerModifier == .option)
    #expect(config.rules.isEmpty)
}

@Test func privateFallbackDecodes() throws {
    let config = try Config.load(from: writeTemp(#"{"fallback":"private"}"#))
    #expect(config.fallback == .privateWindow)
}

@Test func missingFileThrowsMissing() {
    let url = URL(fileURLWithPath: "/nonexistent/safari-router/rules.json")
    #expect(throws: ConfigError.missing(path: url.path)) {
        try Config.load(from: url)
    }
}

@Test func malformedJSONThrowsInvalid() throws {
    try expectInvalid("{ not json")
}

@Test func missingFallbackThrowsInvalid() throws {
    try expectInvalid(#"{"rules":[]}"#)
}

@Test func unknownModifierThrowsInvalid() throws {
    try expectInvalid(#"{"fallback":"Personal","pickerModifier":"hyper"}"#)
}
