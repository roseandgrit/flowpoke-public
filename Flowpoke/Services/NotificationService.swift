import Foundation
import UserNotifications
import AppKit

/// Service for sending distraction alerts and notifications
class NotificationService {
    static let shared = NotificationService()

    private init() {
        requestPermissions()
    }

    // MARK: - Permissions

    func requestPermissions() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                print("Notification permission error: \(error)")
            }
        }
    }

    // MARK: - Distraction Alerts

    /// Send a distraction notification
    func sendDistractionAlert(
        app: String,
        duration: TimeInterval,
        taskName: String,
        style: AlertStyle
    ) {
        switch style {
        case .notification:
            sendSystemNotification(app: app, duration: duration, taskName: taskName)
        case .floatingNudge:
            showFloatingNudge(app: app, duration: duration, taskName: taskName)
        case .both:
            sendSystemNotification(app: app, duration: duration, taskName: taskName)
            showFloatingNudge(app: app, duration: duration, taskName: taskName)
        }
    }

    private func sendSystemNotification(app: String, duration: TimeInterval, taskName: String) {
        let content = UNMutableNotificationContent()
        content.title = "Hey, you're on \(app)"
        content.body = "You've been here for \(formatDuration(duration)). Weren't you working on \"\(taskName)\"?"
        content.categoryIdentifier = "DISTRACTION_ALERT"

        // No sound by default
        content.sound = nil

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil  // Deliver immediately
        )

        UNUserNotificationCenter.current().add(request)
    }

    private func showFloatingNudge(app: String, duration: TimeInterval, taskName: String) {
        // TODO: Show floating nudge window near cursor
        // This will be implemented as a small floating window
        DispatchQueue.main.async {
            // Create and show nudge window
            // For now, just use notification
        }
    }

    // MARK: - Session Notifications

    func sendSessionStarted(taskName: String) {
        let content = UNMutableNotificationContent()
        content.title = "Focus session started"
        content.body = "Working on: \(taskName). You've got this!"
        content.sound = nil

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request)
    }

    func sendSessionCompleted(taskName: String, duration: TimeInterval) {
        let content = UNMutableNotificationContent()
        content.title = "Focus session complete!"
        content.body = "Nice work on \"\(taskName)\"! You focused for \(formatDuration(duration))."
        content.sound = nil

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request)
    }

    func sendBreakReminder() {
        let content = UNMutableNotificationContent()
        content.title = "Time for a break?"
        content.body = "You've been focused for a while. A short break can help maintain productivity."
        content.sound = nil

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Calendar Notifications

    func sendUpcomingMeetingAlert(event: CalendarEvent) {
        let content = UNMutableNotificationContent()
        content.title = "Meeting in \(event.minutesUntilStart) minutes"
        content.body = event.title
        content.sound = nil

        let request = UNNotificationRequest(
            identifier: "meeting-\(event.id)",
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Generic Notifications

    func sendGenericNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = nil

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Helpers

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds) / 60
        let secs = Int(seconds) % 60

        if minutes > 0 {
            return "\(minutes)m \(secs)s"
        } else {
            return "\(secs)s"
        }
    }
}

// MARK: - Notification Actions

extension NotificationService {
    func setupNotificationCategories() {
        let backToFocus = UNNotificationAction(
            identifier: "BACK_TO_FOCUS",
            title: "Back to Focus",
            options: .foreground
        )

        let snooze = UNNotificationAction(
            identifier: "SNOOZE",
            title: "Snooze 5m",
            options: []
        )

        let addToAllowed = UNNotificationAction(
            identifier: "ADD_TO_ALLOWED",
            title: "Allow This App",
            options: []
        )

        let endSession = UNNotificationAction(
            identifier: "END_SESSION",
            title: "End Session",
            options: .destructive
        )

        let distractionCategory = UNNotificationCategory(
            identifier: "DISTRACTION_ALERT",
            actions: [backToFocus, snooze, addToAllowed, endSession],
            intentIdentifiers: []
        )

        let reminderCategory = ReminderService.shared.setupNotificationCategory()

        UNUserNotificationCenter.current().setNotificationCategories([distractionCategory, reminderCategory])
    }
}
