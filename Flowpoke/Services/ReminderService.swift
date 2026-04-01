import Foundation
import Combine
import UserNotifications

/// Manages task reminders - scheduling, persistence, and notification delivery
class ReminderService: ObservableObject {
    static let shared = ReminderService()

    @Published var reminders: [TaskReminder] = []

    /// Active (unfired, unacknowledged) reminders by task ID for quick lookup
    var activeRemindersByTask: [String: TaskReminder] {
        Dictionary(
            reminders.filter { $0.isPending }.map { ($0.taskId, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private let storageKey = "flowpoke.reminders"
    private var checkTimer: Timer?

    private init() {
        loadReminders()
        cleanupOldReminders()
        startCheckTimer()
    }

    // MARK: - Scheduling

    /// Schedule a reminder for a task
    func scheduleReminder(taskId: String, taskTitle: String, inSeconds: TimeInterval) {
        let triggerTime = Date().addingTimeInterval(inSeconds)
        let reminder = TaskReminder(taskId: taskId, taskTitle: taskTitle, triggerTime: triggerTime)

        // Cancel any existing reminder for this task
        cancelReminder(forTaskId: taskId)

        // Add and persist
        reminders.append(reminder)
        saveReminders()

        // Schedule system notification
        scheduleNotification(for: reminder)

        print("Flowpoke: Reminder scheduled for '\(taskTitle)' at \(triggerTime)")
    }

    /// Cancel a reminder for a task
    func cancelReminder(forTaskId taskId: String) {
        let toRemove = reminders.filter { $0.taskId == taskId && $0.isPending }
        for reminder in toRemove {
            UNUserNotificationCenter.current().removePendingNotificationRequests(
                withIdentifiers: [reminder.notificationId]
            )
        }
        reminders.removeAll { $0.taskId == taskId && !$0.acknowledged }
        saveReminders()
    }

    /// Acknowledge (dismiss) a fired reminder
    func acknowledge(reminderId: UUID) {
        if let index = reminders.firstIndex(where: { $0.id == reminderId }) {
            reminders[index].acknowledged = true
            saveReminders()
        }
    }

    /// Acknowledge all fired reminders for a task
    func acknowledgeReminders(forTaskId taskId: String) {
        for i in reminders.indices where reminders[i].taskId == taskId && reminders[i].isFired {
            reminders[i].acknowledged = true
        }
        saveReminders()
    }

    /// Check if a task has an active (pending) reminder
    func hasActiveReminder(forTaskId taskId: String) -> Bool {
        reminders.contains { $0.taskId == taskId && $0.isPending }
    }

    /// Get fired but unacknowledged reminders (for showing notification bubble)
    var firedUnacknowledged: [TaskReminder] {
        reminders.filter { $0.isFired && !$0.acknowledged }
    }

    // MARK: - Notification Scheduling

    private func scheduleNotification(for reminder: TaskReminder) {
        let content = UNMutableNotificationContent()
        content.title = "Reminder: \(reminder.taskTitle)"
        content.body = "Time to check on this task!"
        content.categoryIdentifier = "TASK_REMINDER"
        content.sound = nil  // No audio (user preference)
        content.userInfo = [
            "reminderId": reminder.id.uuidString,
            "taskId": reminder.taskId
        ]

        let interval = reminder.triggerTime.timeIntervalSinceNow
        guard interval > 0 else {
            // Already past - fire immediately
            fireReminder(reminder)
            return
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(
            identifier: reminder.notificationId,
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Flowpoke: Failed to schedule reminder notification: \(error)")
            }
        }
    }

    /// Called when a reminder fires (either from timer check or immediate)
    private func fireReminder(_ reminder: TaskReminder) {
        // Post notification for mascot animation
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .reminderFired,
                object: nil,
                userInfo: [
                    "reminderId": reminder.id.uuidString,
                    "taskId": reminder.taskId,
                    "taskTitle": reminder.taskTitle
                ]
            )
        }
    }

    // MARK: - Timer Check

    /// Periodically check for fired reminders (backup for system notifications)
    private func startCheckTimer() {
        checkTimer?.invalidate()
        checkTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            self?.checkFiredReminders()
        }
    }

    private func checkFiredReminders() {
        let justFired = reminders.filter { $0.isFired && !$0.acknowledged }
        for reminder in justFired {
            fireReminder(reminder)
        }
    }

    // MARK: - Persistence

    private func saveReminders() {
        if let data = try? JSONEncoder().encode(reminders) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func loadReminders() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([TaskReminder].self, from: data) else { return }
        reminders = saved
    }

    /// Remove acknowledged reminders older than 24 hours
    private func cleanupOldReminders() {
        let cutoff = Date().addingTimeInterval(-24 * 60 * 60)
        reminders.removeAll { $0.acknowledged && $0.triggerTime < cutoff }
        saveReminders()
    }

    // MARK: - Notification Categories

    /// Register reminder notification actions (call from AppDelegate)
    func setupNotificationCategory() -> UNNotificationCategory {
        let dismiss = UNNotificationAction(
            identifier: "REMINDER_DISMISS",
            title: "Dismiss",
            options: []
        )

        let snooze15 = UNNotificationAction(
            identifier: "REMINDER_SNOOZE_15",
            title: "Snooze 15m",
            options: []
        )

        let snooze60 = UNNotificationAction(
            identifier: "REMINDER_SNOOZE_60",
            title: "Snooze 1h",
            options: []
        )

        return UNNotificationCategory(
            identifier: "TASK_REMINDER",
            actions: [dismiss, snooze15, snooze60],
            intentIdentifiers: []
        )
    }

    /// Handle notification action response
    func handleNotificationAction(identifier: String, reminderId: String, taskId: String, taskTitle: String) {
        guard let uuid = UUID(uuidString: reminderId) else { return }

        switch identifier {
        case "REMINDER_DISMISS":
            acknowledge(reminderId: uuid)

        case "REMINDER_SNOOZE_15":
            acknowledge(reminderId: uuid)
            scheduleReminder(taskId: taskId, taskTitle: taskTitle, inSeconds: 15 * 60)

        case "REMINDER_SNOOZE_60":
            acknowledge(reminderId: uuid)
            scheduleReminder(taskId: taskId, taskTitle: taskTitle, inSeconds: 60 * 60)

        default:
            break
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let reminderFired = Notification.Name("flowpoke.reminderFired")
}
