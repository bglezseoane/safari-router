import AppKit
import RouterCore

let version = "0.1.2"

/// Debug entry points, for checking the Safari automation from a terminal:
///   SafariRouter --profiles
///   SafariRouter --open <url> <profile|private>
func runDebugCommand(_ arguments: [String]) -> Int32 {
    let driver = SafariDriver()
    do {
        switch arguments.first {
        case "--profiles":
            print(try driver.profiles().joined(separator: ", "))
        case "--open" where arguments.count == 3:
            guard let url = URL(string: arguments[1]) else {
                FileHandle.standardError.write(Data("invalid URL: \(arguments[1])\n".utf8))
                return 2
            }
            let target: Target =
                arguments[2] == Target.privateKeyword ? .privateWindow : .profile(arguments[2])
            try driver.open(url, in: target)
        case "--version":
            print("Safari Router \(version)")
        default:
            FileHandle.standardError.write(
                Data("usage: SafariRouter [--profiles | --open <url> <profile|private>]\n".utf8))
            return 2
        }
        return 0
    } catch {
        FileHandle.standardError.write(Data("error: \(error)\n".utf8))
        return 1
    }
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first?.hasPrefix("--") == true {
    exit(runDebugCommand(arguments))
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
// No Dock icon and no menu bar: the app only reacts to links.
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
