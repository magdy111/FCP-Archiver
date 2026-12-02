// Copyright © 2026 Magdy Matbooly

import Foundation
import UserNotifications

// Shows a macOS notification when a copy or unpack finishes. Only after the user allows it.
enum Notifier {
    static var enabled: Bool {
        if UserDefaults.standard.object(forKey: "notifyDone") == nil { return true }
        return UserDefaults.standard.bool(forKey: "notifyDone")
    }

    static func post(title: String, body: String) {
        guard enabled else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = UNNotificationSound.default
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(request, withCompletionHandler: nil)
        }
    }
}
