import Foundation

/// Represents a task parsed from an Obsidian vault markdown file
struct ObsidianTask: Identifiable {
    let id: UUID = UUID()
    let title: String
    let filePath: URL
    let created: Date?
    let due: Date?
    let priority: Priority?
    let project: String?
    let status: Status
    let tags: [String]

    enum Priority: String, CaseIterable {
        case high
        case medium
        case low
    }

    enum Status: String, CaseIterable {
        case pending
        case inProgress = "in-progress"
        case completed
    }

    var isOverdue: Bool {
        guard let due = due else { return false }
        return due < Date() && status != .completed
    }

    var isDueToday: Bool {
        guard let due = due else { return false }
        return Calendar.current.isDateInToday(due) && status != .completed
    }

    var isHighPriority: Bool {
        return priority == .high && status != .completed
    }
}
