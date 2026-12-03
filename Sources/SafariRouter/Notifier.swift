import Foundation
import UserNotifications

/// Posts user notifications; silently does nothing when they are not allowed.
enum Notifier {
    static func notify(_ body: String) {
        // The notification centre only exists for a real app bundle, not for
        // the bare executable used by the debug commands.
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Safari Router"
            content.body = body
            center.add(
                UNNotificationRequest(
                    identifier: UUID().uuidString, content: content, trigger: nil))
        }
    }
}
