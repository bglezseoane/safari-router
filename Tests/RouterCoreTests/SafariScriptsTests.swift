import Foundation
import Testing

@testable import RouterCore

private let nastyURL = #"https://example.com/?q="a"\b"#

private var allScripts: [String] {
    [
        SafariScripts.listProfileMenuTitles,
        SafariScripts.openInExistingWindow(profile: "Side", url: nastyURL),
        SafariScripts.openInExistingPrivateWindow(profiles: ["Personal", "Side"], url: nastyURL),
        SafariScripts.openInNewWindow(profile: "Side", at: 3, url: nastyURL),
        SafariScripts.openInNewPrivateWindow(profiles: ["Personal", "Side"], url: nastyURL),
    ]
}

private var newWindowScripts: [String] {
    Array(allScripts.suffix(2))
}

/// A background Safari, or one restoring its last session, may put another
/// window in front of the one just opened, so the URL must go to the window
/// that is new, never to whichever window is first.
@Test func newWindowIsFoundByIdNotByOrder() {
    for script in newWindowScripts {
        #expect(script.contains("id of every window"))
        #expect(!script.contains("of window 1"))
        #expect(!script.contains("count of windows"))
    }
}

@Test func newProfileWindowMustBelongToTheProfile() {
    let script = SafariScripts.openInNewWindow(profile: "Side", at: 3, url: "https://example.com")
    #expect(script.contains(#"is "Side""#))
    #expect(script.contains(#"starts with "Side — ""#))
}

@Test func newPrivateWindowMustBelongToNoProfile() {
    let script = SafariScripts.openInNewPrivateWindow(
        profiles: ["Personal", "Side"], url: "https://example.com")
    for profile in ["Personal", "Side"] {
        #expect(script.contains("is \"\(profile)\""))
    }
}

/// Compiling catches syntax errors and reserved words used as variables,
/// without running anything against Safari.
@Test func allScriptsCompile() {
    for source in allScripts {
        var error: NSDictionary?
        let compiled = NSAppleScript(source: source)?.compileAndReturnError(&error)
        #expect(compiled == true, "\(error ?? [:])\n\(source)")
    }
}

/// Right after Safari launches its menu bar exists before the menus are
/// filled in, so the scripts wait for the File menu's first item.
@Test func waitsForTheFileMenuToBePopulated() {
    for script in allScripts {
        #expect(
            script.contains(
                "repeat until (exists menu item 1 of menu 1 of menu bar item 3 of menu bar 1 of process \"Safari\")"
            ))
    }
}

@Test func literalEscapesQuotesAndBackslashes() {
    #expect(SafariScripts.literal(#"a"b\c"#) == #""a\"b\\c""#)
}

@Test func openInNewWindowUsesPositionOnly() {
    let script = SafariScripts.openInNewWindow(profile: "Side", at: 3, url: "https://example.com")
    #expect(
        script.contains(
            "menu item 3 of menu 1 of menu item 1 of menu 1 of menu bar item 3 of menu bar 1"))
    #expect(!script.contains("Nueva"))
    #expect(!script.contains("New Window"))
}

@Test func privateUsesItemTwo() {
    let script = SafariScripts.openInNewPrivateWindow(profiles: ["Side"], url: "https://example.com")
    #expect(script.contains("click menu item 2 of menu 1 of menu bar item 3 of menu bar 1"))
}

@Test func urlIsEmbeddedAsLiteral() {
    let escaped = SafariScripts.literal(nastyURL)
    for script in allScripts.dropFirst() {
        #expect(script.contains(escaped))
        #expect(!script.replacingOccurrences(of: escaped, with: "").contains(#"q="a""#))
    }
}

@Test func profileNameIsEmbeddedAsLiteral() {
    let script = SafariScripts.openInExistingWindow(profile: #"Wo"rk"#, url: "https://example.com")
    #expect(script.contains(#""Wo\"rk""#))
    #expect(!script.contains(#""Wo"rk""#))
}

@Test func noFixedDelays() throws {
    let regex = try NSRegularExpression(pattern: #"delay ([0-9.]+)"#)
    for script in allScripts {
        let range = NSRange(script.startIndex..., in: script)
        for match in regex.matches(in: script, range: range) {
            let value = Double(script[Range(match.range(at: 1), in: script)!])!
            #expect(value <= 0.1)
        }
        // Every wait is a bounded poll, so each delay sits inside a repeat.
        #expect(script.components(separatedBy: "delay").count - 1
            == script.components(separatedBy: "repeat until").count - 1)
    }
}

/// Safari launching cold, or opening the first window of a profile, has been
/// seen to take several seconds; a short poll gives up while it is on its way
/// and the link then opens a second time, plainly.
@Test func pollsWaitAtLeastTenSeconds() throws {
    let regex = try NSRegularExpression(pattern: #"if tries > ([0-9]+) then error"#)
    for script in allScripts {
        let range = NSRange(script.startIndex..., in: script)
        let matches = regex.matches(in: script, range: range)
        #expect(!matches.isEmpty)
        for match in matches {
            let tries = Int(script[Range(match.range(at: 1), in: script)!])!
            #expect(Double(tries) * 0.1 >= 10, "\(script)")
        }
    }
}

@Test func existingWindowChecksBothNameForms() {
    let script = SafariScripts.openInExistingWindow(profile: "Side", url: "https://example.com")
    #expect(script.contains(#"is "Side""#))
    #expect(script.contains(#"starts with "Side — ""#))
}

@Test func privateWindowExcludesEveryProfile() {
    let script = SafariScripts.openInExistingPrivateWindow(
        profiles: ["Personal", "Side"], url: "https://example.com")
    for profile in ["Personal", "Side"] {
        #expect(script.contains("is \"\(profile)\""))
        #expect(script.contains("starts with \"\(profile) — \""))
    }
}

/// A reused window may sit minimized in the Dock; the new tab must be seen.
@Test func reuseScriptsRestoreMinimizedWindows() {
    for script in [
        SafariScripts.openInExistingWindow(profile: "Side", url: "https://example.com"),
        SafariScripts.openInExistingPrivateWindow(profiles: ["Side"], url: "https://example.com"),
    ] {
        #expect(script.contains("set miniaturized of w to false"))
    }
}

@Test func reuseScriptsIgnoreWindowsWithoutTabs() {
    #expect(
        SafariScripts.openInExistingWindow(profile: "Side", url: "https://example.com")
            .contains("count of tabs of w"))
    #expect(
        SafariScripts.openInExistingPrivateWindow(profiles: ["Side"], url: "https://example.com")
            .contains("count of tabs of w"))
}
