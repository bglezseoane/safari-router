/// AppleScript sources that drive Safari.
///
/// Safari has no API for profiles, so windows are created through its File
/// menu. Menu items are addressed by position, never by title, so the scripts
/// work in any system language: the File menu is the third menu bar item, its
/// first item holds the per-profile submenu and its second item opens a
/// private window.
public enum SafariScripts {
    private static let fileMenu = "menu 1 of menu bar item 3 of menu bar 1"

    /// Launches Safari if needed and waits for its File menu. The menu bar
    /// exists before its menus are filled in, so the first item is the signal.
    private static let waitForSafari = """
        tell application "Safari" to launch
        tell application "System Events"
            set tries to 0
            repeat until (exists menu item 1 of \(fileMenu) of process "Safari")
                set tries to tries + 1
                if tries > 150 then error "Safari menus not available"
                delay 0.1
            end repeat
        end tell
        """

    /// An AppleScript string literal, quotes included.
    public static func literal(_ s: String) -> String {
        let escaped = s.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    /// Returns the titles of the per-profile menu items; an empty list when
    /// Safari has no profiles.
    public static let listProfileMenuTitles = """
        \(waitForSafari)
        tell application "System Events" to tell process "Safari"
            if not (exists menu 1 of menu item 1 of \(fileMenu)) then return {}
            return name of every menu item of menu 1 of menu item 1 of \(fileMenu)
        end tell
        """

    /// Opens `url` as a new tab in a window of `profile`. Returns true if such
    /// a window existed.
    public static func openInExistingWindow(profile: String, url: String) -> String {
        reuseScript(condition: nameBelongs(to: profile), url: url)
    }

    /// Opens `url` as a new tab in a private window, which is a browser window
    /// that belongs to none of `profiles`. Returns true if one existed.
    public static func openInExistingPrivateWindow(profiles: [String], url: String) -> String {
        let owned = profiles.map(nameBelongs(to:)).joined(separator: " or ")
        return reuseScript(condition: owned.isEmpty ? "true" : "not (\(owned))", url: url)
    }

    /// Opens a new window of `profile` through the File menu and loads `url`
    /// in it. `index` is the 1-based position of the profile in the submenu.
    public static func openInNewWindow(profile: String, at index: Int, url: String) -> String {
        newWindowScript(
            item: "menu item \(index) of menu 1 of menu item 1 of \(fileMenu)",
            condition: nameBelongs(to: profile), url: url)
    }

    /// Opens a new private window through the File menu and loads `url` in
    /// it. A private window belongs to none of `profiles`.
    public static func openInNewPrivateWindow(profiles: [String], url: String) -> String {
        let owned = profiles.map(nameBelongs(to:)).joined(separator: " or ")
        return newWindowScript(
            item: "menu item 2 of \(fileMenu)",
            condition: owned.isEmpty ? "true" : "not (\(owned))", url: url)
    }

    /// A window shows its profile as its whole name or as a prefix followed by
    /// an em dash.
    private static func nameBelongs(to profile: String) -> String {
        "n is \(literal(profile)) or n starts with \(literal(profile + " — "))"
    }

    /// The new window is the one whose id was not there before the click and
    /// whose name satisfies `condition`. Neither the window count nor the
    /// window order identify it: Safari in the background may keep another
    /// window in front, and one restoring its last session adds windows too.
    private static func newWindowScript(item: String, condition: String, url: String) -> String {
        """
        \(waitForSafari)
        tell application "Safari" to set knownIDs to id of every window
        tell application "System Events" to tell process "Safari"
            click \(item)
        end tell
        tell application "Safari"
            set target to missing value
            set tries to 0
            repeat until target is not missing value
                set tries to tries + 1
                if tries > 100 then error "Safari did not open a new window"
                delay 0.1
                repeat with w in windows
                    try
                        set n to name of w
                        considering case
                            set wanted to (id of w is not in knownIDs) and (\(condition))
                        end considering
                        if wanted then
                            set target to contents of w
                            exit repeat
                        end if
                    end try
                end repeat
            end repeat
            set URL of current tab of target to \(literal(url))
            set index of target to 1
            activate
        end tell
        return true
        """
    }

    /// Windows without tabs (Settings and the like) are skipped. A minimized
    /// window is restored, or the new tab would stay hidden in the Dock.
    private static func reuseScript(condition: String, url: String) -> String {
        """
        \(waitForSafari)
        tell application "Safari"
            repeat with w in windows
                try
                    set n to name of w
                    considering case
                        set wanted to ((count of tabs of w) > 0) and (\(condition))
                    end considering
                    if wanted then
                        tell w to set current tab to (make new tab with properties {URL:\(literal(url))})
                        set miniaturized of w to false
                        set index of w to 1
                        activate
                        return true
                    end if
                end try
            end repeat
        end tell
        return false
        """
    }
}
