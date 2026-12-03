import AppKit
import ApplicationServices
import RouterCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private struct Request {
        let url: URL
        /// Modifier keys held when the link arrived.
        let modifiers: NSEvent.ModifierFlags
    }

    private let driver = SafariDriver()
    private var pending: [Request] = []
    private var draining = false
    private var receivedURL = false
    private var showingSetup = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Launched by hand rather than by a link: offer the setup window. A
        // link that starts the app arrives right after launch, hence the wait.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if !self.receivedURL { self.showSetup() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSetup()
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        receivedURL = true
        let modifiers = NSEvent.modifierFlags
        pending += urls.map { Request(url: $0, modifiers: modifiers) }
        drain()
    }

    /// Handles links one at a time, in arrival order.
    private func drain() {
        guard !draining else { return }
        draining = true
        Task { @MainActor in
            while !pending.isEmpty {
                await handle(pending.removeFirst())
            }
            draining = false
        }
    }

    @MainActor
    private func handle(_ request: Request) async {
        let url = request.url
        let config = Result { try Config.load(from: Config.defaultURL) }
            .mapError { $0 as? ConfigError ?? .invalid(reason: $0.localizedDescription) }

        do {
            let profiles = try driver.profiles()

            var override: Target?
            let pickerKey = (try? config.get())?.pickerModifier ?? .option
            if request.modifiers.contains(pickerKey.flag), url.scheme?.hasPrefix("http") == true {
                guard let choice = await pickTarget(profiles: profiles) else {
                    Log.write("\(url.absoluteString)  →  cancelled in picker")
                    return
                }
                override = choice
            }

            switch decide(url: url, config: config, profiles: profiles, override: override) {
            case .open(let target, let origin):
                try driver.open(url, in: target, profiles: profiles)
                Log.write("\(url.absoluteString)  →  \(target.label)  (\(origin.label))")
            case .plain(let reason):
                openPlainly(url, reason: reason)
            }
        } catch {
            openPlainly(url, reason: Self.explain(error))
        }
    }

    private func openPlainly(_ url: URL, reason: String) {
        driver.openPlainly(url)
        Log.write("\(url.absoluteString)  →  plain: \(reason.isEmpty ? "not a web link" : reason)")
        if !reason.isEmpty {
            Notifier.notify("\(reason) The link was opened in Safari as is.")
        }
    }

    private static func explain(_ error: Error) -> String {
        switch error {
        case DriverError.accessibilityDenied:
            return "Safari Router needs Accessibility access "
                + "(System Settings > Privacy & Security > Accessibility)."
        case DriverError.automationDenied:
            return "Safari Router is not allowed to control Safari "
                + "(System Settings > Privacy & Security > Automation)."
        case DriverError.unknownProfile(let name):
            return "Safari has no profile named \"\(name)\"."
        case DriverError.script(let message):
            return "Safari automation failed: \(message)."
        default:
            return "\(error.localizedDescription)."
        }
    }

    // MARK: - Setup window

    private var isDefaultBrowser: Bool {
        guard let probe = URL(string: "https://example.com") else { return false }
        return NSWorkspace.shared.urlForApplication(toOpen: probe)?.standardizedFileURL
            == Bundle.main.bundleURL.standardizedFileURL
    }

    private var rulesFileExists: Bool {
        FileManager.default.fileExists(atPath: Config.defaultURL.path)
    }

    /// Shows status and the one-off setup actions.
    private func showSetup() {
        guard !showingSetup else { return }
        showingSetup = true
        defer { showingSetup = false }
        NSApp.activate(ignoringOtherApps: true)

        let mark = { (ok: Bool) in ok ? "✓" : "✗" }
        let alert = NSAlert()
        alert.messageText = "Safari Router"
        alert.informativeText = """
            Opens each link in the Safari profile chosen by your rules.

            \(mark(isDefaultBrowser))  Default browser
            \(mark(AXIsProcessTrusted()))  Accessibility access
            \(mark(rulesFileExists))  Rules file

            Rules: \(Config.defaultURL.path)
            Log: \(Log.fileURL.path)
            """
        alert.addButton(withTitle: "Close")
        alert.addButton(withTitle: "Set as Default Browser")
        alert.addButton(withTitle: "Grant Accessibility Access…")
        alert.addButton(withTitle: rulesFileExists ? "Show Rules File" : "Create Rules File")
        alert.addButton(withTitle: "Quit Safari Router")

        switch alert.runModal().rawValue {
        case 1001:
            for scheme in ["http", "https"] {
                NSWorkspace.shared.setDefaultApplication(
                    at: Bundle.main.bundleURL, toOpenURLsWithScheme: scheme)
            }
            // The system asks for confirmation in its own dialog.
            return
        case 1002:
            let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            _ = AXIsProcessTrustedWithOptions(prompt as CFDictionary)
            return
        case 1003:
            if !rulesFileExists { createRulesFile() }
            NSWorkspace.shared.activateFileViewerSelecting([Config.defaultURL])
            return
        case 1004:
            NSApp.terminate(nil)
        default:
            return
        }
    }

    private func createRulesFile() {
        let fallback = (try? driver.profiles())?.first ?? "Personal"
        let example = """
            {
              "fallback": "\(fallback)",
              "pickerModifier": "option",
              "rules": [
                { "match": "*.example.com", "target": "\(fallback)" },
                { "match": "example.org/private/*", "target": "private" }
              ]
            }

            """
        let url = Config.defaultURL
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? example.write(to: url, atomically: true, encoding: .utf8)
    }
}

extension Modifier {
    var flag: NSEvent.ModifierFlags {
        switch self {
        case .option: return .option
        case .shift: return .shift
        case .control: return .control
        case .command: return .command
        case .function: return .function
        }
    }
}

extension Target {
    var label: String {
        switch self {
        case .profile(let name): return name
        case .privateWindow: return "private"
        }
    }
}

extension Origin {
    var label: String {
        switch self {
        case .rule(let pattern): return "rule \(pattern)"
        case .fallback: return "fallback"
        case .picker: return "picker"
        }
    }
}
