import Foundation

// MARK: - Context Model

struct ProductivityContext {
    let dateString: String
    let timeString: String
    let totalTrackedTime: String
    let focusSessionTime: String
    let topApps: String
    let currentStatus: String
    let recentActivity: String
    let calendarEvents: String
    let tasks: String

    static func build() -> ProductivityContext {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .full

        let timeFormatter = DateFormatter()
        timeFormatter.timeStyle = .short

        let now = Date()

        // Get data from database
        let db = DatabaseService.shared
        let totalFocus = db.getTotalFocusTimeForDate(now)
        let appUsage = db.getAppUsageForDate(now)

        let topAppsStr = appUsage.prefix(5).map { "\($0.appName): \(formatDuration($0.seconds))" }.joined(separator: ", ")

        // Get current status
        let appState = AppState.shared
        let statusStr: String
        if let session = appState.currentSession {
            statusStr = "In focus session: \(session.taskName)"
        } else {
            statusStr = "Not in a focus session"
        }

        // Build calendar events string
        let calendarStr: String
        if appState.todayEvents.isEmpty {
            calendarStr = "No calendar events today (or calendar not connected)"
        } else {
            calendarStr = appState.todayEvents.map { event in
                let status: String
                if event.isCurrentlyActive {
                    status = " [NOW]"
                } else if event.isUpcoming {
                    status = " (in \(event.minutesUntilStart)m)"
                } else {
                    status = " (past)"
                }
                let attendeeStr = event.attendees.isEmpty ? "" : " with \(event.attendees.joined(separator: ", "))"
                return "- \(event.formattedTimeRange): \(event.title)\(attendeeStr)\(status)"
            }.joined(separator: "\n")
        }

        // Build tasks string
        let tasksStr: String
        if appState.tasksByProject.isEmpty {
            tasksStr = "No tasks loaded (or Todoist not connected)"
        } else {
            var lines: [String] = []
            for group in appState.tasksByProject {
                lines.append("[\(group.project)]")
                for task in group.tasks.prefix(10) {
                    let dueStr: String
                    if let due = task.due {
                        if task.isOverdue {
                            dueStr = " (OVERDUE)"
                        } else if task.isDueToday {
                            dueStr = " (due today)"
                        } else {
                            let fmt = DateFormatter()
                            fmt.dateFormat = "MMM d"
                            dueStr = " (due \(fmt.string(from: due)))"
                        }
                    } else {
                        dueStr = ""
                    }
                    let priorityStr = task.isHighPriority ? " ⚡" : ""
                    lines.append("  - \(task.title)\(dueStr)\(priorityStr)")
                }
            }
            tasksStr = lines.joined(separator: "\n")
        }

        return ProductivityContext(
            dateString: dateFormatter.string(from: now),
            timeString: timeFormatter.string(from: now),
            totalTrackedTime: formatDuration(Int(appUsage.reduce(0) { $0 + $1.seconds })),
            focusSessionTime: formatDuration(Int(totalFocus)),
            topApps: topAppsStr.isEmpty ? "No activity tracked yet" : topAppsStr,
            currentStatus: statusStr,
            recentActivity: "Activity tracking data",
            calendarEvents: calendarStr,
            tasks: tasksStr
        )
    }

    private static func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}
