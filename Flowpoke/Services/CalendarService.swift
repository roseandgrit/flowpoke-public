import Foundation
import EventKit
import Combine

/// Service for calendar integration using native EventKit (reads from macOS Calendar app)
class CalendarService: ObservableObject {
    static let shared = CalendarService()

    private let eventStore = EKEventStore()

    @Published var isConnected: Bool = false
    @Published var todayEvents: [CalendarEvent] = []
    @Published var error: String?

    private init() {
        checkAuthorizationStatus()
    }

    // MARK: - Authorization

    private func checkAuthorizationStatus() {
        let status = EKEventStore.authorizationStatus(for: .event)
        DispatchQueue.main.async {
            if #available(macOS 14.0, *) {
                self.isConnected = (status == .fullAccess)
            } else {
                self.isConnected = (status == .authorized)
            }
        }

        if isConnected {
            Task {
                await fetchTodayEvents()
            }
        }
    }

    func requestAccess() {
        if #available(macOS 14.0, *) {
            eventStore.requestFullAccessToEvents { [weak self] granted, error in
                DispatchQueue.main.async {
                    if granted {
                        self?.isConnected = true
                        self?.error = nil
                        AppState.shared.googleCalendarConnected = true
                        NotificationCenter.default.post(name: .calendarConnected, object: nil)
                        print("Flowpoke: Calendar access granted")
                        Task {
                            await self?.fetchTodayEvents()
                        }
                    } else {
                        self?.isConnected = false
                        self?.error = error?.localizedDescription ?? "Calendar access denied"
                        print("Flowpoke: Calendar access denied - \(error?.localizedDescription ?? "unknown")")
                    }
                }
            }
        } else {
            eventStore.requestAccess(to: .event) { [weak self] granted, error in
                DispatchQueue.main.async {
                    if granted {
                        self?.isConnected = true
                        self?.error = nil
                        AppState.shared.googleCalendarConnected = true
                        NotificationCenter.default.post(name: .calendarConnected, object: nil)
                        print("Flowpoke: Calendar access granted")
                        Task {
                            await self?.fetchTodayEvents()
                        }
                    } else {
                        self?.isConnected = false
                        self?.error = error?.localizedDescription ?? "Calendar access denied"
                        print("Flowpoke: Calendar access denied")
                    }
                }
            }
        }
    }

    // MARK: - Fetch Events

    func fetchTodayEvents() async {
        guard isConnected else {
            print("Flowpoke: Cannot fetch events - not connected")
            return
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let predicate = eventStore.predicateForEvents(
            withStart: startOfDay,
            end: endOfDay,
            calendars: nil // All calendars
        )

        let ekEvents = eventStore.events(matching: predicate)

        let events = ekEvents.map { ekEvent -> CalendarEvent in
            let attendees = ekEvent.attendees?.compactMap { $0.name ?? $0.url.absoluteString } ?? []

            return CalendarEvent(
                id: ekEvent.eventIdentifier,
                title: ekEvent.title ?? "Untitled",
                startTime: ekEvent.startDate,
                endTime: ekEvent.endDate,
                attendees: attendees,
                isAllDay: ekEvent.isAllDay,
                calendarName: ekEvent.calendar.title
            )
        }.sorted { $0.startTime < $1.startTime }

        await MainActor.run {
            self.todayEvents = events

            // Update AppState
            AppState.shared.todayEvents = events

            // Find current and next events
            let now = Date()
            AppState.shared.currentEvent = events.first { $0.isCurrentlyActive }
            AppState.shared.nextEvent = events.first { $0.startTime > now }

            print("Flowpoke: Fetched \(events.count) calendar events from \(Set(events.map { $0.calendarName }).count) calendars")
        }
    }

    // MARK: - Disconnect

    func disconnect() {
        isConnected = false
        todayEvents = []
        AppState.shared.googleCalendarConnected = false
        AppState.shared.todayEvents = []
        AppState.shared.currentEvent = nil
        AppState.shared.nextEvent = nil
        print("Flowpoke: Calendar disconnected")
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let calendarConnected = Notification.Name("calendarConnected")
    static let sessionTimeUpdated = Notification.Name("sessionTimeUpdated")
    static let widgetOpacityChanged = Notification.Name("widgetOpacityChanged")
    static let widgetClicked = Notification.Name("widgetClicked")
    static let openPopoverFromWidget = Notification.Name("openPopoverFromWidget")
    static let widgetExpandedChanged = Notification.Name("widgetExpandedChanged")
}
