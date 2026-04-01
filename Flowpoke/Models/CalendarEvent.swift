import Foundation

struct CalendarEvent: Identifiable, Codable {
    let id: String
    let title: String
    let startTime: Date
    let endTime: Date
    let attendees: [String]
    let isAllDay: Bool
    let calendarName: String

    var isCurrentlyActive: Bool {
        let now = Date()
        return now >= startTime && now <= endTime
    }

    var isUpcoming: Bool {
        Date() < startTime
    }

    var timeUntilStart: TimeInterval {
        startTime.timeIntervalSinceNow
    }

    var duration: TimeInterval {
        endTime.timeIntervalSince(startTime)
    }

    var formattedTimeRange: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short

        if isAllDay {
            return "All day"
        }

        return "\(formatter.string(from: startTime)) - \(formatter.string(from: endTime))"
    }

    var minutesUntilStart: Int {
        Int(timeUntilStart / 60)
    }
}

// MARK: - Mock Data

extension CalendarEvent {
    static let mockEvents: [CalendarEvent] = [
        CalendarEvent(
            id: "1",
            title: "Team Standup",
            startTime: Date().addingTimeInterval(60 * 30),
            endTime: Date().addingTimeInterval(60 * 45),
            attendees: ["Sarah", "Mike", "Alex"],
            isAllDay: false,
            calendarName: "Work"
        ),
        CalendarEvent(
            id: "2",
            title: "Focus: API Design",
            startTime: Date().addingTimeInterval(60 * 60),
            endTime: Date().addingTimeInterval(60 * 180),
            attendees: [],
            isAllDay: false,
            calendarName: "Work"
        ),
    ]
}
