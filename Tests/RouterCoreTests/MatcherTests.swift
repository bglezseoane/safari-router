import Foundation
import Testing

@testable import RouterCore

@Test(arguments: [
    ("*.acme.com", "https://a.b.acme.com/x?y=1", true),
    ("*.acme.com", "https://acme.com", true),
    ("*.acme.com", "https://notacme.com", false),
    ("github.com", "https://GitHub.com/any/path", true),
    ("GITHUB.com", "https://github.com", true),
    ("github.com", "https://gist.github.com", false),
    ("github.com/acme-*/*", "https://github.com/acme-aa/repo/issues/1", true),
    ("github.com/acme-*/*", "https://github.com/other/repo", false),
    ("github.com/foo", "https://github.com/foo/bar", false),
    ("github.com/foo", "https://github.com/foo?tab=readme#top", true),
    ("example.com/", "https://example.com", true),
    ("*jira*", "https://jira.example.com", true),
    ("example.com", "http://example.com:8080/x", true),
    ("example.com", "file:///tmp/a.html", false),
    ("a.b+c.com", "https://a.b+c.com", true),
    ("a.b+c.com", "https://axbbc.com", false),
    ("", "https://example.com", false),
])
func patternMatching(pattern: String, url: String, expected: Bool) {
    #expect(matches(pattern: pattern, url: URL(string: url)!) == expected)
}
