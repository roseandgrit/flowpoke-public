import Foundation

/// Represents a task from Todoist
struct TodoistTask: Identifiable {
    let id: UUID = UUID()
    let todoistId: String  // The actual Todoist task ID
    let title: String
    let description: String?
    let projectId: String?
    let due: Date?
    let priority: Priority
    let labels: [String]
    let url: String?
    let createdAt: Date?
    var order: Int  // Position within project (mutable for drag reorder)

    enum Priority: Int, CaseIterable {
        case normal = 1
        case medium = 2
        case high = 3
        case urgent = 4

        var displayName: String {
            switch self {
            case .normal: return "Normal"
            case .medium: return "Medium"
            case .high: return "High"
            case .urgent: return "Urgent"
            }
        }
    }

    var isOverdue: Bool {
        guard let due = due else { return false }
        return due < Calendar.current.startOfDay(for: Date())
    }

    var isDueToday: Bool {
        guard let due = due else { return false }
        return Calendar.current.isDateInToday(due)
    }

    var isHighPriority: Bool {
        return priority == .high || priority == .urgent
    }

    /// Initialize from Sync v1 API response
    init(from api: TodoistAPITask) {
        self.todoistId = api.id
        self.title = api.content
        self.description = api.description
        self.projectId = api.projectId
        self.priority = Priority(rawValue: api.priority) ?? .normal
        self.labels = api.labels ?? []
        self.url = api.url
        self.order = api.childOrder ?? 0

        // Parse due date
        if let dueInfo = api.due {
            if let datetime = dueInfo.datetime {
                // Full datetime
                let formatter = ISO8601DateFormatter()
                formatter.formatOptions = [.withInternetDateTime]
                self.due = formatter.date(from: datetime)
            } else if let dateString = dueInfo.date {
                // Date only
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd"
                self.due = formatter.date(from: dateString)
            } else {
                self.due = nil
            }
        } else {
            self.due = nil
        }

        // Parse created date (addedAt in Sync v1, was createdAt in REST v2)
        if let createdString = api.addedAt {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime]
            self.createdAt = formatter.date(from: createdString)
        } else {
            self.createdAt = nil
        }
    }

    /// Manual initializer for testing
    init(todoistId: String, title: String, description: String? = nil, projectId: String? = nil,
         due: Date? = nil, priority: Priority = .normal, labels: [String] = [],
         url: String? = nil, createdAt: Date? = nil, order: Int = 0) {
        self.todoistId = todoistId
        self.title = title
        self.description = description
        self.projectId = projectId
        self.due = due
        self.priority = priority
        self.labels = labels
        self.url = url
        self.createdAt = createdAt
        self.order = order
    }
}

// MARK: - Internal API struct (for decoding)

/// Sync v1 API response struct (field names match snake_case → camelCase via decoder)
struct TodoistAPITask: Decodable {
    let id: String
    let content: String
    let description: String?
    let projectId: String?
    let sectionId: String?
    let parentId: String?
    let childOrder: Int?    // Sync v1 (was "order" in REST v2)
    let priority: Int
    let due: TodoistDue?
    let url: String?        // May not be present in Sync v1 (decodes to nil)
    let labels: [String]?
    let addedAt: String?    // Sync v1 (was "createdAt" in REST v2)
    let checked: Bool?      // Sync v1: true = completed
    let isDeleted: Bool?    // Sync v1: true = deleted

    struct TodoistDue: Decodable {
        let string: String?
        let date: String?
        let isRecurring: Bool?
        let datetime: String?
        let timezone: String?
    }
}
