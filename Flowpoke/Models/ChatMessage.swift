import Foundation

struct ChatMessage: Identifiable, Codable {
    let id: UUID
    let role: ChatRole
    let content: String
    let timestamp: Date

    init(
        id: UUID = UUID(),
        role: ChatRole,
        content: String,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.timestamp = timestamp
    }
}

enum ChatRole: String, Codable {
    case user
    case assistant
    case system
}

// MARK: - Example Queries

extension ChatMessage {
    static let exampleQueries: [String] = [
        "How much time did I spend on Discord today?",
        "What distracted me most this morning?",
        "Summarize my productivity today",
        "What was I doing at 2pm?",
        "Compare today to yesterday",
        "How many focus sessions did I complete?",
        "What apps did I use during my last focus session?",
    ]
}
