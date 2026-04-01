import SwiftUI
import Combine

/// Global application state
class AppState: ObservableObject {
    static let shared = AppState()

    // MARK: - Theme
    @Published var currentTheme: Theme = .amethyst

    // MARK: - Focus Session
    @Published var currentSession: FocusSession?
    @Published var focusState: FocusState = .idle
    @Published var sessionTimeRemaining: TimeInterval = 0

    // MARK: - Activity Tracking
    @Published var currentApp: String = ""
    @Published var currentWindowTitle: String = ""
    @Published var isDistracted: Bool = false
    @Published var distractionDuration: TimeInterval = 0
    @Published var distractionStartTime: Date?
    @Published var distractionAlertSent: Bool = false

    // MARK: - Calendar
    @Published var todayEvents: [CalendarEvent] = []
    @Published var currentEvent: CalendarEvent?
    @Published var nextEvent: CalendarEvent?

    // MARK: - Chat
    @Published var chatMessages: [ChatMessage] = []
    @Published var isLoadingChat: Bool = false

    // MARK: - Settings
    @Published var showFloatingWidget: Bool = true
    @Published var alertStyle: AlertStyle = .notification
    @Published var graceperiodSeconds: Int = 30
    @Published var googleCalendarConnected: Bool = false

    // MARK: - To-Do Integration
    @Published var todoIntegrationEnabled: Bool = false
    @Published var taskSource: TaskSource = .todoist  // Default to Todoist
    @Published var pendingTaskCount: Int = 0
    @Published var overdueTaskCount: Int = 0
    @Published var hasPendingTasks: Bool = false
    @Published var isVaultAccessible: Bool = false
    @Published var isTodoistConnected: Bool = false
    @Published var pendingObsidianTasks: [ObsidianTask] = []
    @Published var pendingTodoistTasks: [TodoistTask] = []

    // Project visibility toggles (project ID -> visible)
    @Published var visibleProjects: Set<String> = []
    @Published var allProjectsVisible: Bool = true  // Show all by default

    // Task editing state
    @Published var editingTaskId: String? = nil

    // Task adding state
    @Published var isAddingTask: Bool = false
    @Published var addTaskProjectId: String? = nil

    private var obsidianService: ObsidianTaskService { ObsidianTaskService.shared }
    private var todoistService: TodoistService { TodoistService.shared }

    /// Tasks grouped by project (cached to prevent flickering)
    @Published var tasksByProject: [(project: String, projectId: String?, tasks: [TodoistTask])] = []

    /// Rebuild the cached tasksByProject grouping
    private func rebuildTasksByProject() {
        let grouped = Dictionary(grouping: pendingTodoistTasks) { $0.projectId ?? "none" }
        tasksByProject = grouped.map { (projectId, tasks) in
            let projectName = todoistService.projectName(for: projectId == "none" ? nil : projectId)
            let sorted = tasks.sorted { $0.order < $1.order }
            return (project: projectName, projectId: projectId == "none" ? nil : projectId, tasks: sorted)
        }.sorted { $0.project < $1.project }
    }

    // MARK: - Task Reordering

    /// Move a task to another task's position within the same project group
    func moveTaskToPosition(fromId: String, toId: String, inProjectId: String?) {
        let matchId = inProjectId ?? "none"
        guard let groupIndex = tasksByProject.firstIndex(where: { ($0.projectId ?? "none") == matchId }) else { return }

        var tasks = tasksByProject[groupIndex].tasks
        guard let fromIndex = tasks.firstIndex(where: { $0.todoistId == fromId }),
              let toIndex = tasks.firstIndex(where: { $0.todoistId == toId }),
              fromIndex != toIndex else { return }

        let task = tasks.remove(at: fromIndex)
        tasks.insert(task, at: toIndex)

        // Update order values
        for i in tasks.indices {
            tasks[i].order = i + 1
        }

        // Update group
        let group = tasksByProject[groupIndex]
        tasksByProject[groupIndex] = (project: group.project, projectId: group.projectId, tasks: tasks)

        // Sync order values back to pendingTodoistTasks so rebuildTasksByProject preserves order
        for task in tasks {
            if let flatIndex = pendingTodoistTasks.firstIndex(where: { $0.todoistId == task.todoistId }) {
                pendingTodoistTasks[flatIndex].order = task.order
            }
        }
    }

    /// Persist current task order to Todoist via Sync API (call on drop)
    func persistTaskOrder(forProjectId projectId: String?) {
        let matchId = projectId ?? "none"
        guard let groupIndex = tasksByProject.firstIndex(where: { ($0.projectId ?? "none") == matchId }) else { return }

        let tasks = tasksByProject[groupIndex].tasks
        let items = tasks.enumerated().map { (index, task) in
            (id: task.todoistId, order: index + 1)
        }

        todoistService.reorderTasks(items)
    }

    /// Filtered tasks based on visible projects
    var filteredTodoistTasks: [TodoistTask] {
        if allProjectsVisible {
            return pendingTodoistTasks
        }
        return pendingTodoistTasks.filter { task in
            guard let projectId = task.projectId else { return visibleProjects.contains("none") }
            return visibleProjects.contains(projectId)
        }
    }

    /// Toggle visibility of a project
    func toggleProject(_ projectId: String?) {
        let id = projectId ?? "none"
        if visibleProjects.contains(id) {
            visibleProjects.remove(id)
        } else {
            visibleProjects.insert(id)
        }
        allProjectsVisible = false
        saveProjectVisibility()
    }

    /// Show all projects
    func showAllProjects() {
        allProjectsVisible = true
        saveProjectVisibility()
    }

    private func saveProjectVisibility() {
        UserDefaults.standard.set(Array(visibleProjects), forKey: "visibleTodoistProjects")
        UserDefaults.standard.set(allProjectsVisible, forKey: "allTodoistProjectsVisible")
    }

    private func loadProjectVisibility() {
        if let saved = UserDefaults.standard.array(forKey: "visibleTodoistProjects") as? [String] {
            visibleProjects = Set(saved)
        }
        allProjectsVisible = UserDefaults.standard.bool(forKey: "allTodoistProjectsVisible")
        // Default to showing all if nothing saved
        if !UserDefaults.standard.contains(key: "allTodoistProjectsVisible") {
            allProjectsVisible = true
        }
    }

    // MARK: - Alert Escalation Settings
    @Published var breakDurationMinutes: Int = 5          // 2, 5, 10, 15, 30
    @Published var alertSecondDelaySeconds: Int = 30      // 15, 30, 45, 60
    @Published var alertThirdDelayMinutes: Int = 2        // 1, 2, 5, 10

    // MARK: - Alert State
    @Published var currentAlertLevel: Int = 0             // 0 = none, 1-3 = escalation level
    @Published var lastProductiveApp: String = ""         // For "Back to Work" button

    // MARK: - Deep Flow Tracking
    @Published var undisturbedFocusStart: Date?           // When current uninterrupted focus began

    /// How long the user has been focusing without any distraction
    var undisturbedFocusDuration: TimeInterval {
        guard focusState == .focusing, !isDistracted,
              let start = undisturbedFocusStart else { return 0 }
        return Date().timeIntervalSince(start)
    }

    // MARK: - Stats
    @Published var todayFocusTime: TimeInterval = 0
    @Published var todayDistractionTime: TimeInterval = 0

    // MARK: - Task Auto-Refresh
    private(set) var lastTaskRefreshTime: Date?
    private var taskAutoRefreshTimer: Timer?
    private static let taskRefreshInterval: TimeInterval = 60 * 60  // 60 minutes
    private static let taskStaleThreshold: TimeInterval = 5 * 60    // 5 minutes

    private var cancellables = Set<AnyCancellable>()
    private var sessionTimer: Timer?
    private var statsRefreshTimer: Timer?
    private var distractionAccumulator: TimeInterval = 0
    private var lastDistractionCheck: Date?

    private init() {
        loadSettings()
        loadTodayStats()
        loadProjectVisibility()
        startStatsRefreshTimer()
        startTaskAutoRefreshTimer()

        // Rebuild task grouping when projects load (fixes "Unknown" names)
        TodoistService.shared.$projects
            .dropFirst()
            .sink { [weak self] _ in
                self?.rebuildTasksByProject()
            }
            .store(in: &cancellables)

        // Refresh tasks when app becomes active (if stale)
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == Bundle.main.bundleIdentifier else { return }
            self?.refreshTasksIfStale()
        }
    }

    /// Start 60-minute auto-refresh timer for Todoist tasks
    private func startTaskAutoRefreshTimer() {
        taskAutoRefreshTimer?.invalidate()
        taskAutoRefreshTimer = Timer.scheduledTimer(withTimeInterval: Self.taskRefreshInterval, repeats: true) { [weak self] _ in
            self?.refreshTodoStatus()
            print("Flowpoke: Auto-refreshed tasks (60-min timer)")
        }
    }

    /// Refresh tasks only if last refresh was more than 5 minutes ago
    func refreshTasksIfStale() {
        guard let lastRefresh = lastTaskRefreshTime else {
            refreshTodoStatus()
            return
        }
        let elapsed = Date().timeIntervalSince(lastRefresh)
        if elapsed >= Self.taskStaleThreshold {
            refreshTodoStatus()
            print("Flowpoke: Refreshed stale tasks (\(Int(elapsed))s since last refresh)")
        }
    }

    // MARK: - Stats Loading

    /// Load today's focus and distraction stats
    func loadTodayStats() {
        // Load focus time from database (time during focus sessions)
        todayFocusTime = DatabaseService.shared.getTotalFocusTimeForDate(Date())

        // Load distraction time from UserDefaults (accumulated per day)
        let todayKey = distractionTimeKey(for: Date())
        todayDistractionTime = UserDefaults.standard.double(forKey: todayKey)

        print("Flowpoke: Loaded stats - Focus: \(Int(todayFocusTime))s, Distracted: \(Int(todayDistractionTime))s")
    }

    /// Start timer to refresh stats periodically
    private func startStatsRefreshTimer() {
        statsRefreshTimer?.invalidate()
        statsRefreshTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.loadTodayStats()
        }
    }

    /// Track distraction time during active session
    func trackDistractionTime() {
        guard currentSession != nil, isDistracted else {
            lastDistractionCheck = nil
            return
        }

        let now = Date()
        if let lastCheck = lastDistractionCheck {
            let elapsed = now.timeIntervalSince(lastCheck)
            distractionAccumulator += elapsed
            todayDistractionTime += elapsed

            // Save to UserDefaults periodically (every 5 seconds of distraction)
            if distractionAccumulator >= 5 {
                let todayKey = distractionTimeKey(for: Date())
                UserDefaults.standard.set(todayDistractionTime, forKey: todayKey)
                distractionAccumulator = 0
            }
        }
        lastDistractionCheck = now
    }

    private func distractionTimeKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return "flowpoke.distraction.\(formatter.string(from: date))"
    }

    /// Save current distraction time to UserDefaults
    func saveDistractionTime() {
        let todayKey = distractionTimeKey(for: Date())
        UserDefaults.standard.set(todayDistractionTime, forKey: todayKey)
    }

    // MARK: - Focus Session Methods

    func startFocusSession(taskName: String, allowedApps: [String], duration: TimeInterval?, forceFullScreen: Bool = false) {
        let session = FocusSession(
            id: UUID(),
            taskName: taskName,
            startTime: Date(),
            allowedApps: allowedApps,
            duration: duration,
            forceFullScreen: forceFullScreen
        )

        currentSession = session
        focusState = .focusing
        sessionTimeRemaining = duration ?? 0
        isDistracted = false
        distractionDuration = 0
        distractionStartTime = nil
        distractionAlertSent = false
        undisturbedFocusStart = Date()

        // Save session to database
        DatabaseService.shared.saveSession(session)

        // Send start notification
        NotificationService.shared.sendSessionStarted(taskName: taskName)

        if let duration = duration {
            startSessionTimer(duration: duration)
        }

        print("Flowpoke: Focus session started - \(taskName)")
    }

    func endFocusSession() {
        sessionTimer?.invalidate()
        sessionTimer = nil

        if var session = currentSession {
            session.endTime = Date()
            session.status = .completed
            DatabaseService.shared.saveSession(session)

            // Send completion notification
            NotificationService.shared.sendSessionCompleted(taskName: session.taskName, duration: session.elapsedTime)
        }

        currentSession = nil
        focusState = .idle
        sessionTimeRemaining = 0
        isDistracted = false
        distractionDuration = 0
        distractionStartTime = nil
        distractionAlertSent = false
        undisturbedFocusStart = nil

        // Notify to update menu bar back to daily total
        NotificationCenter.default.post(name: .sessionTimeUpdated, object: nil)

        print("Flowpoke: Focus session ended")
    }

    func pauseSession() {
        sessionTimer?.invalidate()
        focusState = .onBreak
        undisturbedFocusStart = nil
        print("Flowpoke: Session paused")
    }

    func resumeSession() {
        if sessionTimeRemaining > 0 {
            startSessionTimer(duration: sessionTimeRemaining)
        }
        focusState = .focusing
        undisturbedFocusStart = Date()
        print("Flowpoke: Session resumed")
    }

    /// Add an app to the current session's allowed apps list
    func addAppToCurrentSession(_ appName: String) {
        guard var session = currentSession else {
            print("Flowpoke: No active session to add app to")
            return
        }

        // Don't add if already in the list
        guard !session.allowedApps.contains(appName) else {
            print("Flowpoke: \(appName) already in allowed apps")
            return
        }

        session.allowedApps.append(appName)
        currentSession = session

        // Reset distraction state since this app is now allowed
        isDistracted = false
        distractionDuration = 0
        distractionStartTime = nil
        distractionAlertSent = false
        undisturbedFocusStart = Date()  // Restart deep flow timer

        print("Flowpoke: Added \(appName) to allowed apps for this session")
    }

    private func startSessionTimer(duration: TimeInterval) {
        sessionTimer?.invalidate()

        sessionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }

            DispatchQueue.main.async {
                if self.sessionTimeRemaining > 0 {
                    self.sessionTimeRemaining -= 1
                    // Notify to sync menu bar display
                    NotificationCenter.default.post(name: .sessionTimeUpdated, object: nil)
                } else {
                    self.endFocusSession()
                }
            }
        }
    }

    // MARK: - Chat

    func sendChatQuery(_ query: String) {
        guard !query.isEmpty else { return }

        // Add user message
        let userMessage = ChatMessage(role: .user, content: query)
        chatMessages.append(userMessage)
        isLoadingChat = true

        // Send to Claude CLI (uses Max subscription)
        Task {
            do {
                let context = ProductivityContext.build()
                let response = try await ClaudeCLIService.shared.query(query, context: context)

                await MainActor.run {
                    let assistantMessage = ChatMessage(role: .assistant, content: response)
                    self.chatMessages.append(assistantMessage)
                    self.isLoadingChat = false
                }
            } catch {
                await MainActor.run {
                    let errorMessage = ChatMessage(role: .assistant, content: "Sorry, I couldn't process that: \(error.localizedDescription)")
                    self.chatMessages.append(errorMessage)
                    self.isLoadingChat = false
                }
            }
        }
    }

    // MARK: - To-Do Integration

    func refreshTodoStatus() {
        debugLog("refreshTodoStatus() called, source=\(taskSource)")

        // Always try Todoist if connected (regardless of toggle)
        if todoistService.isApiConnected {
            refreshTodoistTasks()
            return
        }

        // Fall back to Obsidian if integration enabled
        guard todoIntegrationEnabled else {
            debugLog("Todo integration disabled and Todoist not connected - early return")
            pendingTaskCount = 0
            overdueTaskCount = 0
            hasPendingTasks = false
            pendingObsidianTasks = []
            pendingTodoistTasks = []
            return
        }

        if taskSource == .obsidian {
            refreshObsidianTasks()
        }
    }

    private func refreshObsidianTasks() {
        isVaultAccessible = obsidianService.isVaultAccessible
        debugLog("Obsidian: accessible=\(isVaultAccessible)")

        guard isVaultAccessible else {
            pendingTaskCount = 0
            overdueTaskCount = 0
            hasPendingTasks = false
            pendingObsidianTasks = []
            return
        }

        let tasks = obsidianService.fetchTasks()
        debugLog("Obsidian: Found \(tasks.count) tasks")
        pendingObsidianTasks = tasks
        pendingTaskCount = tasks.count
        overdueTaskCount = tasks.filter { $0.isOverdue }.count
        hasPendingTasks = pendingTaskCount > 0
    }

    private func refreshTodoistTasks() {
        isTodoistConnected = todoistService.isApiConnected
        debugLog("Todoist: connected=\(isTodoistConnected)")

        guard isTodoistConnected else {
            pendingTaskCount = 0
            overdueTaskCount = 0
            hasPendingTasks = false
            pendingTodoistTasks = []
            tasksByProject = []
            return
        }

        // Fetch projects first, then tasks (fixes "Unknown" project names)
        todoistService.fetchProjects { [weak self] in
            guard let self = self else { return }
            self.todoistService.fetchTasks { [weak self] tasks in
                guard let self = self else { return }
                self.debugLog("Todoist: Found \(tasks.count) tasks")
                self.pendingTodoistTasks = tasks
                self.pendingTaskCount = tasks.count
                self.overdueTaskCount = tasks.filter { $0.isOverdue }.count
                self.hasPendingTasks = self.pendingTaskCount > 0
                self.rebuildTasksByProject()
                self.lastTaskRefreshTime = Date()
            }
        }
    }

    private func debugLog(_ msg: String) {
        let log = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("flowpoke-debug.log")
        let line = "[\(Date())] \(msg)\n"
        if let data = line.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: log.path),
               let h = try? FileHandle(forWritingTo: log) {
                h.seekToEndOfFile(); h.write(data); try? h.close()
            } else { try? data.write(to: log) }
        }
    }

    // MARK: - Task Editing

    func startEditing(_ task: TodoistTask) {
        editingTaskId = task.todoistId
    }

    func cancelEditing() {
        editingTaskId = nil
    }

    // MARK: - Task Adding

    func startAddingTask(projectId: String? = nil) {
        isAddingTask = true
        addTaskProjectId = projectId
    }

    func cancelAddingTask() {
        isAddingTask = false
        addTaskProjectId = nil
    }

    func saveNewTask(content: String, projectId: String?, dueString: String?) {
        guard !content.trimmingCharacters(in: .whitespaces).isEmpty else {
            cancelAddingTask()
            return
        }

        isAddingTask = false
        addTaskProjectId = nil

        todoistService.addTask(content: content, projectId: projectId, dueString: dueString) { [weak self] success in
            if success {
                self?.refreshTodoStatus()
            }
        }
    }

    func saveTaskEdit(task: TodoistTask, newTitle: String, newDueString: String?, clearDue: Bool = false, newProjectId: String?? = nil) {
        // Optimistic update: apply changes locally before API responds
        let newDue = clearDue ? nil : parseDueString(newDueString, fallback: task.due)
        let effectiveProjectId: String? = newProjectId == nil ? task.projectId : newProjectId!
        let updatedTask = TodoistTask(
            todoistId: task.todoistId,
            title: newTitle,
            description: task.description,
            projectId: effectiveProjectId,
            due: newDue,
            priority: task.priority,
            labels: task.labels,
            url: task.url,
            createdAt: task.createdAt
        )

        if let index = pendingTodoistTasks.firstIndex(where: { $0.todoistId == task.todoistId }) {
            pendingTodoistTasks[index] = updatedTask
            rebuildTasksByProject()
        }
        editingTaskId = nil

        // Fire API call, refresh from server on completion to stay in sync
        todoistService.updateTask(task, newContent: newTitle, newDueString: newDueString, clearDue: clearDue) { [weak self] success in
            if success {
                self?.refreshTodoStatus()
            }
        }

        // Move to different project if changed (item_move is a separate Sync command)
        if let newPid = newProjectId, newPid != task.projectId {
            todoistService.moveTask(task, toProjectId: newPid) { [weak self] success in
                if success {
                    self?.refreshTodoStatus()
                }
            }
        }
    }

    private func parseDueString(_ dueString: String?, fallback: Date?) -> Date? {
        guard let dueString = dueString else { return fallback }
        let cal = Calendar.current
        switch dueString.lowercased() {
        case "today": return cal.startOfDay(for: Date())
        case "tomorrow": return cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))
        case "next week": return cal.date(byAdding: .day, value: 7, to: cal.startOfDay(for: Date()))
        default: return fallback
        }
    }

    func openTasks() {
        switch taskSource {
        case .obsidian:
            openTasksInObsidian()
        case .todoist:
            todoistService.openTodoist()
        }
    }

    private func openTasksInObsidian() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let tasksPath = home.appendingPathComponent("Documents/obsidian-vault/Projects/Tasks")

        // Open Work.md by default (the main task file)
        let filePath = "Projects/Tasks/Work"
        let encodedPath = filePath.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? filePath
        let obsidianURL = URL(string: "obsidian://open?vault=obsidian-vault&file=\(encodedPath)")

        if let url = obsidianURL {
            NSWorkspace.shared.open(url)
        } else {
            NSWorkspace.shared.open(tasksPath)
        }
    }

    // MARK: - Settings

    private func loadSettings() {
        // Load from UserDefaults
        let defaults = UserDefaults.standard

        if let themeId = defaults.string(forKey: "selectedTheme"),
           let theme = Theme.allThemes.first(where: { $0.id == themeId }) {
            currentTheme = theme
        }

        showFloatingWidget = defaults.bool(forKey: "showFloatingWidget")
        if !defaults.contains(key: "showFloatingWidget") {
            showFloatingWidget = true  // Default
        }

        graceperiodSeconds = defaults.integer(forKey: "graceperiodSeconds")
        if graceperiodSeconds == 0 {
            graceperiodSeconds = 30  // Default
        }

        if let alertStyleRaw = defaults.string(forKey: "alertStyle"),
           let style = AlertStyle(rawValue: alertStyleRaw) {
            alertStyle = style
        }

        // To-do integration
        todoIntegrationEnabled = defaults.bool(forKey: "todoIntegrationEnabled")
        if let sourceRaw = defaults.string(forKey: "taskSource"),
           let source = TaskSource(rawValue: sourceRaw) {
            taskSource = source
        }

        // Alert escalation settings
        breakDurationMinutes = defaults.integer(forKey: "breakDurationMinutes")
        if breakDurationMinutes == 0 { breakDurationMinutes = 5 }

        alertSecondDelaySeconds = defaults.integer(forKey: "alertSecondDelaySeconds")
        if alertSecondDelaySeconds == 0 { alertSecondDelaySeconds = 30 }

        alertThirdDelayMinutes = defaults.integer(forKey: "alertThirdDelayMinutes")
        if alertThirdDelayMinutes == 0 { alertThirdDelayMinutes = 2 }
    }

    func saveSettings() {
        let defaults = UserDefaults.standard
        defaults.set(currentTheme.id, forKey: "selectedTheme")
        defaults.set(showFloatingWidget, forKey: "showFloatingWidget")
        defaults.set(graceperiodSeconds, forKey: "graceperiodSeconds")
        defaults.set(alertStyle.rawValue, forKey: "alertStyle")

        // To-do integration
        defaults.set(todoIntegrationEnabled, forKey: "todoIntegrationEnabled")
        defaults.set(taskSource.rawValue, forKey: "taskSource")

        // Alert escalation settings
        defaults.set(breakDurationMinutes, forKey: "breakDurationMinutes")
        defaults.set(alertSecondDelaySeconds, forKey: "alertSecondDelaySeconds")
        defaults.set(alertThirdDelayMinutes, forKey: "alertThirdDelayMinutes")

        print("Flowpoke: Settings saved")
    }
}

// MARK: - Alert Style

enum AlertStyle: String, CaseIterable {
    case notification = "Notification"
    case floatingNudge = "Floating Nudge"
    case both = "Both"
}

// MARK: - Task Source

enum TaskSource: String, CaseIterable {
    case obsidian = "Obsidian"
    case todoist = "Todoist"
}

// MARK: - UserDefaults Extension

extension UserDefaults {
    func contains(key: String) -> Bool {
        return object(forKey: key) != nil
    }
}
