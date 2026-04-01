import Foundation

/// A reminder attached to a Todoist task
struct TaskReminder: Identifiable, Codable {
    let id: UUID
    let taskId: String       // Todoist task ID
    let taskTitle: String    // For notification display
    let triggerTime: Date
    var acknowledged: Bool
    let createdAt: Date

    init(taskId: String, taskTitle: String, triggerTime: Date) {
        self.id = UUID()
        self.taskId = taskId
        self.taskTitle = taskTitle
        self.triggerTime = triggerTime
        self.acknowledged = false
        self.createdAt = Date()
    }

    var isFired: Bool {
        Date() >= triggerTime
    }

    var isPending: Bool {
        !isFired && !acknowledged
    }

    /// Notification identifier for UNNotificationCenter
    var notificationId: String {
        "flowpoke-reminder-\(id.uuidString)"
    }
}
