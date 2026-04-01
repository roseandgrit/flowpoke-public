import Foundation

/// Represents a logged activity period
struct Activity: Identifiable, Codable {
    let id: UUID
    let timestamp: Date
    let appName: String
    let windowTitle: String
    let durationSeconds: Int
    let category: AppCategory
    let sessionId: UUID?  // nil if not during a focus session

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        appName: String,
        windowTitle: String,
        durationSeconds: Int,
        category: AppCategory = .uncategorized,
        sessionId: UUID? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.appName = appName
        self.windowTitle = windowTitle
        self.durationSeconds = durationSeconds
        self.category = category
        self.sessionId = sessionId
    }
}

/// Categories for apps
enum AppCategory: String, Codable, CaseIterable {
    case work = "Work"
    case communication = "Communication"
    case entertainment = "Entertainment"
    case social = "Social"
    case productivity = "Productivity"
    case development = "Development"
    case design = "Design"
    case writing = "Writing"
    case browsing = "Browsing"
    case uncategorized = "Uncategorized"

    var color: String {
        switch self {
        case .work: return "blue"
        case .communication: return "green"
        case .entertainment: return "red"
        case .social: return "pink"
        case .productivity: return "purple"
        case .development: return "orange"
        case .design: return "cyan"
        case .writing: return "indigo"
        case .browsing: return "yellow"
        case .uncategorized: return "gray"
        }
    }
}

/// Default app categorizations
let defaultAppCategories: [String: AppCategory] = [
    // Development
    "Xcode": .development,
    "Visual Studio Code": .development,
    "Terminal": .development,
    "iTerm": .development,
    "Cursor": .development,
    "Sublime Text": .development,

    // Communication
    "Slack": .communication,
    "Discord": .communication,
    "Messages": .communication,
    "Mail": .communication,
    "Microsoft Teams": .communication,
    "Zoom": .communication,
    "Beeper": .communication,

    // Social
    "Twitter": .social,
    "Facebook": .social,
    "Instagram": .social,
    "TikTok": .social,

    // Entertainment
    "Spotify": .entertainment,
    "Music": .entertainment,
    "Netflix": .entertainment,
    "YouTube": .entertainment,
    "Kindle": .entertainment,
    "Books": .entertainment,

    // Productivity
    "Notion": .productivity,
    "Obsidian": .productivity,
    "Notes": .productivity,
    "Reminders": .productivity,
    "Calendar": .productivity,
    "Fantastical": .productivity,

    // Design
    "Figma": .design,
    "Sketch": .design,
    "Adobe Photoshop": .design,
    "Canva": .design,

    // Writing
    "iA Writer": .writing,
    "Ulysses": .writing,
    "Bear": .writing,

    // Browsing
    "Safari": .browsing,
    "Chrome": .browsing,
    "Arc": .browsing,
    "Firefox": .browsing,
    "Dia": .browsing,
]
