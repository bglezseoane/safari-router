import AppKit
import ApplicationServices
import RouterCore

enum DriverError: Error {
    case accessibilityDenied
    case automationDenied
    case unknownProfile(String)
    case script(String)
}

/// Runs the scripts of `SafariScripts` against the real Safari.
struct SafariDriver {
    private static let safariBundleID = "com.apple.Safari"

    /// Profile names in the order of Safari's menu; empty without profiles.
    func profiles() throws -> [String] {
        let result = try run(SafariScripts.listProfileMenuTitles)
        guard result.numberOfItems > 0 else { return [] }
        let titles = (1...result.numberOfItems).compactMap {
            result.atIndex($0)?.stringValue
        }
        return profileNames(fromMenuTitles: titles)
    }

    /// Opens `url` in `target`: a new tab if a window of it exists, a new
    /// window otherwise. Pass `profiles` when already known to save a lookup.
    func open(_ url: URL, in target: Target, profiles known: [String]? = nil) throws {
        let profiles = try known ?? self.profiles()
        let address = url.absoluteString
        switch target {
        case .profile(let name):
            guard let position = profiles.firstIndex(of: name) else {
                throw DriverError.unknownProfile(name)
            }
            if try run(SafariScripts.openInExistingWindow(profile: name, url: address))
                .booleanValue
            {
                return
            }
            _ = try run(
                SafariScripts.openInNewWindow(profile: name, at: position + 1, url: address))
        case .privateWindow:
            if try run(
                SafariScripts.openInExistingPrivateWindow(profiles: profiles, url: address)
            ).booleanValue {
                return
            }
            _ = try run(SafariScripts.openInNewPrivateWindow(profiles: profiles, url: address))
        }
    }

    /// Hands the URL to Safari with no profile handling. Safari is addressed
    /// explicitly: asking for the default browser would call this app again.
    func openPlainly(_ url: URL) {
        guard
            let safari = NSWorkspace.shared.urlForApplication(
                withBundleIdentifier: Self.safariBundleID)
        else { return }
        NSWorkspace.shared.open(
            [url], withApplicationAt: safari, configuration: NSWorkspace.OpenConfiguration())
    }

    private func run(_ source: String) throws -> NSAppleEventDescriptor {
        var errorInfo: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            throw DriverError.script("could not compile script")
        }
        let result = script.executeAndReturnError(&errorInfo)
        guard let errorInfo else { return result }

        let code = errorInfo[NSAppleScript.errorNumber] as? Int ?? 0
        let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "unknown error"
        // -1743: the user has not allowed this app to control the target app.
        if code == -1743 { throw DriverError.automationDenied }
        // System Events refuses UI scripting without Accessibility access
        // (-1719 or -25211 depending on the call that hits it first).
        if code == -1719 || code == -25211 || !AXIsProcessTrusted() {
            throw DriverError.accessibilityDenied
        }
        throw DriverError.script("\(message) (\(code))")
    }
}
