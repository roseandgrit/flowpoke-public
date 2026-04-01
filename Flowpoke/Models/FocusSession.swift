import Foundation

struct FocusSession: Identifiable, Codable {
    let id: UUID
    var taskName: String
    var startTime: Date
    var endTime: Date?
    var allowedApps: [String]
    var duration: TimeInterval?  // nil = no time limit
    var status: SessionStatus
    var forceFullScreen: Bool    // Lock to one window in full screen

    init(
        id: UUID = UUID(),
        taskName: String,
        startTime: Date = Date(),
        endTime: Date? = nil,
        allowedApps: [String] = [],
        duration: TimeInterval? = nil,
        status: SessionStatus = .active,
        forceFullScreen: Bool = false
    ) {
        self.id = id
        self.taskName = taskName
        self.startTime = startTime
        self.endTime = endTime
        self.allowedApps = allowedApps
        self.duration = duration
        self.status = status
        self.forceFullScreen = forceFullScreen
    }

    var elapsedTime: TimeInterval {
        let end = endTime ?? Date()
        return end.timeIntervalSince(startTime)
    }

    var isActive: Bool {
        status == .active
    }
}

enum SessionStatus: String, Codable {
    case active
    case completed
    case cancelled
    case paused
}

// MARK: - Preset Sessions

extension FocusSession {
    // Default always-allowed apps (used if user hasn't customized)
    static let defaultAlwaysAllowed: [String] = [
        "Monologue",      // Dictation - never penalize
        "Spotify",        // Background music
        "Xcode",          // Required for Flowpoke to run
        "Flowpoke",       // This app
        "Finder",         // System utility
    ]

    // Apps that should always be allowed — reads from UserDefaults, falls back to defaults
    static var alwaysAllowed: [String] {
        get {
            if let saved = UserDefaults.standard.stringArray(forKey: "alwaysAllowedApps") {
                return saved
            }
            return defaultAlwaysAllowed
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "alwaysAllowedApps")
        }
    }

    static var presets: [(name: String, apps: [String], duration: TimeInterval?)] {
        [
            ("Deep Work", ["Claude", "Warp", "Terminal", "Cursor", "Dia"] + alwaysAllowed, 25 * 60),
            ("Writing", ["Roam", "Granola", "Dia", "Claude"] + alwaysAllowed, 25 * 60),
            ("Coding", ["Xcode", "Warp", "Terminal", "Cursor", "Dia", "Claude"] + alwaysAllowed, 45 * 60),
            ("Meetings", ["Granola", "Slack", "Discord", "Zoom", "Dia"] + alwaysAllowed, nil),
            ("Communication", ["Slack", "Discord", "Messages", "Beeper", "Dia", "Roam"] + alwaysAllowed, nil),
            ("Research", ["Dia", "Claude", "Roam", "Kindle"] + alwaysAllowed, 25 * 60),
            ("Reading", ["Kindle", "Dia", "Roam"] + alwaysAllowed, nil),
        ]
    }
}
