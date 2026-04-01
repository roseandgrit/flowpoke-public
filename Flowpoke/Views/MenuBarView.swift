import SwiftUI
import UniformTypeIdentifiers

struct MenuBarView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var themeManager = ThemeManager.shared
    @ObservedObject private var reminderService = ReminderService.shared
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow
    @State private var chatInput: String = ""
    @State private var showingStartSession: Bool = false
    @State private var draggedTaskId: String? = nil
    @State private var reminderMenuTaskId: String? = nil
    @State private var isChatExpanded: Bool = false
    @State private var showingThemePicker: Bool = false

    var theme: Theme { themeManager.current }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerSection

            Divider()
                .background(theme.textSecondary.opacity(0.3))

            // Current status
            statusSection

            Divider()
                .background(theme.textSecondary.opacity(0.3))

            // Quick stats
            statsSection

            // Tasks / Chat toggle area
            if isChatExpanded {
                Divider()
                    .background(theme.textSecondary.opacity(0.3))

                chatSection
            } else {
                // Tasks section (show if Todoist is connected - tasks load async)
                if appState.isTodoistConnected {
                    Divider()
                        .background(theme.textSecondary.opacity(0.3))

                    tasksSection
                }

                Divider()
                    .background(theme.textSecondary.opacity(0.3))

                // Collapsed chat input
                chatInputBar
            }

            Divider()
                .background(theme.textSecondary.opacity(0.3))

            // Actions
            actionsSection
        }
        .frame(width: 320)
        .background(popoverBackground)
        .foregroundColor(theme.text)
    }

    @ViewBuilder
    private var popoverBackground: some View {
        if let gradientColors = theme.gradientColors {
            LinearGradient(
                colors: gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            theme.background
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack {
            Text("Flowpoke")
                .font(.headline)
                .fontWeight(.bold)

            Spacer()

            // Theme picker (SwiftUI popover to preserve emoji colors)
            Button {
                showingThemePicker.toggle()
            } label: {
                Text(theme.emoji)
                    .font(.title2)
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showingThemePicker, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Theme.allThemes) { t in
                        Button {
                            themeManager.setTheme(t)
                            showingThemePicker = false
                        } label: {
                            HStack(spacing: 8) {
                                Text(t.emoji)
                                    .font(.title3)
                                Text(t.name)
                                    .font(.body)
                                Spacer()
                                if t.id == theme.id {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(theme.accent)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
                .frame(width: 180)
                .background(popoverBackground)
                .foregroundColor(theme.text)
            }
        }
        .padding()
    }

    // MARK: - Status

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let session = appState.currentSession {
                // Active session
                HStack {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 8, height: 8)

                    Text(session.taskName)
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Spacer()

                    if session.duration != nil {
                        Text(formatTime(appState.sessionTimeRemaining))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundColor(theme.textSecondary)
                    }
                }

                // Allowed apps
                HStack(spacing: 4) {
                    ForEach(session.allowedApps.prefix(4), id: \.self) { app in
                        Text(app)
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.white.opacity(0.2))
                            .cornerRadius(4)
                    }
                    if session.allowedApps.count > 4 {
                        Text("+\(session.allowedApps.count - 4)")
                            .font(.caption2)
                            .foregroundColor(theme.textSecondary)
                    }
                }

                // Session controls
                HStack {
                    Button(action: { appState.pauseSession() }) {
                        Label("Pause", systemImage: "pause.fill")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button(action: { appState.endFocusSession() }) {
                        Label("End Session", systemImage: "stop.fill")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.plain)
                }
            } else {
                // No active session
                HStack {
                    Image(systemName: "circle.dotted")
                        .foregroundColor(theme.textSecondary)
                    Text("No active session")
                        .font(.subheadline)
                        .foregroundColor(theme.textSecondary)
                }

                Button(action: { showingStartSession = true }) {
                    HStack {
                        Image(systemName: "play.fill")
                        Text("Start Focus Session")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(theme.accent)
                    .foregroundColor(.white)
                    .cornerRadius(theme.cornerRadius / 2)
                }
                .buttonStyle(.plain)
                .sheet(isPresented: $showingStartSession) {
                    StartSessionSheet(isPresented: $showingStartSession)
                        .environmentObject(appState)
                }
            }

            // Next event
            if let nextEvent = appState.nextEvent {
                HStack {
                    Image(systemName: "calendar")
                        .foregroundColor(theme.textSecondary)
                    Text("Next: \(nextEvent.title)")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                    Text("in \(nextEvent.minutesUntilStart)m")
                        .font(.caption)
                        .foregroundColor(theme.accent)
                }
            }
        }
        .padding()
    }

    // MARK: - Stats

    private var statsSection: some View {
        HStack(spacing: 16) {
            StatBox(
                title: "Focus",
                value: formatTime(appState.todayFocusTime),
                icon: "target",
                theme: theme
            )

            StatBox(
                title: "Distractions",
                value: formatTime(appState.todayDistractionTime),
                icon: "exclamationmark.triangle",
                theme: theme
            )
        }
        .padding()
    }

    // MARK: - Tasks

    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "checklist")
                    .foregroundColor(theme.text)
                Text("Tasks")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(theme.text)
                Spacer()
                Text("\(appState.pendingTaskCount)")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(theme.text)

                Button(action: { appState.startAddingTask() }) {
                    Image(systemName: "plus")
                        .font(.caption)
                        .foregroundColor(theme.text)
                }
                .buttonStyle(.plain)
                .help("Add task")

                Button(action: { appState.refreshTodoStatus() }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                        .foregroundColor(theme.text)
                }
                .buttonStyle(.plain)
                .help("Refresh tasks")

                Button(action: { appState.openTasks() }) {
                    Image(systemName: "arrow.up.right.square")
                        .font(.caption)
                        .foregroundColor(theme.text)
                }
                .buttonStyle(.plain)
                .help(appState.taskSource == .todoist ? "Open Todoist" : "Open in Obsidian")
            }

            if appState.hasPendingTasks {
                // Project filter toggles
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        // "All" button
                        Button(action: { appState.showAllProjects() }) {
                            Text("All")
                                .font(.caption2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(appState.allProjectsVisible ? theme.accent : Color.white.opacity(0.15))
                                .foregroundColor(appState.allProjectsVisible ? .white : theme.text)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)

                        // Project toggles
                        ForEach(appState.tasksByProject, id: \.projectId) { group in
                            Button(action: { appState.toggleProject(group.projectId) }) {
                                HStack(spacing: 4) {
                                    Text(group.project)
                                        .font(.caption2)
                                    Text("(\(group.tasks.count))")
                                        .font(.caption2)
                                        .foregroundColor(projectIsVisible(group.projectId) ? .white.opacity(0.7) : theme.textSecondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(projectIsVisible(group.projectId) ? theme.accent : Color.white.opacity(0.15))
                                .foregroundColor(projectIsVisible(group.projectId) ? .white : theme.text)
                                .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Add task row (inline)
                if appState.isAddingTask {
                    TaskAddRow(theme: theme, projectId: appState.addTaskProjectId)
                        .environmentObject(appState)
                }

                // Task list - grouped by project (scrollable with themed scrollbar)
                ThemedScrollView(.vertical, theme: theme) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(appState.tasksByProject.filter { projectIsVisible($0.projectId) }, id: \.project) { group in
                            // Project header
                            Text(group.project)
                                .font(.caption2)
                                .fontWeight(.semibold)
                                .foregroundColor(theme.textSecondary)
                                .padding(.top, 4)

                            // Tasks in this project
                            ForEach(group.tasks) { task in
                                if appState.editingTaskId == task.todoistId {
                                    TaskEditRow(task: task, theme: theme)
                                        .environmentObject(appState)
                                } else {
                                    HStack(alignment: .top, spacing: 4) {
                                        // Drag handle
                                        Image(systemName: "line.3.horizontal")
                                            .font(.system(size: 8))
                                            .foregroundColor(theme.textSecondary.opacity(0.4))
                                            .frame(width: 12, height: 16)

                                        Button(action: { toggleTodoistTask(task) }) {
                                            Image(systemName: "circle")
                                                .font(.system(size: 12))
                                                .foregroundColor(taskColor(task))
                                        }
                                        .buttonStyle(.plain)

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(task.title)
                                                .font(.caption)
                                                .foregroundColor(task.isOverdue ? .orange : theme.text)
                                                .lineLimit(2)

                                            if let due = task.due {
                                                Text(formatDueDate(due))
                                                    .font(.caption2)
                                                    .foregroundColor(task.isOverdue ? .orange : theme.textSecondary)
                                            }
                                        }

                                        Spacer()

                                        // Reminder bell
                                        ReminderBellButton(task: task, theme: theme)
                                    }
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 8)
                                    .background(task.isHighPriority ? Color.orange.opacity(0.15) : Color.white.opacity(0.1))
                                    .cornerRadius(6)
                                    .opacity(draggedTaskId == task.todoistId ? 0.5 : 1.0)
                                    .onDrag {
                                        draggedTaskId = task.todoistId
                                        return NSItemProvider(object: task.todoistId as NSString)
                                    }
                                    .onDrop(of: [UTType.text], delegate: TaskReorderDelegate(
                                        targetTask: task,
                                        projectId: group.projectId,
                                        draggedTaskId: $draggedTaskId,
                                        appState: appState
                                    ))
                                    .onTapGesture {
                                        appState.startEditing(task)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.trailing, 8) // Space for scrollbar
                }
                .frame(height: 200)
            } else {
                // Show loading/empty state
                HStack {
                    Spacer()
                    Text("Loading tasks...")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                }
                .padding(.vertical, 8)
            }
        }
        .padding()
    }

    private func taskColor(_ task: TodoistTask) -> Color {
        if task.isOverdue { return .red }
        switch task.priority {
        case .urgent: return .red
        case .high: return .orange
        case .medium: return .blue
        default: return theme.textSecondary
        }
    }

    private func formatDueDate(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInTomorrow(date) {
            return "Tomorrow"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d"
            return formatter.string(from: date)
        }
    }

    private func toggleObsidianTask(_ task: ObsidianTask) {
        ObsidianTaskService.shared.markTaskComplete(task)
        appState.refreshTodoStatus()
    }

    private func toggleTodoistTask(_ task: TodoistTask) {
        TodoistService.shared.completeTask(task) { success in
            if success {
                self.appState.refreshTodoStatus()
            }
        }
    }

    private func projectIsVisible(_ projectId: String?) -> Bool {
        if appState.allProjectsVisible { return true }
        let id = projectId ?? "none"
        return appState.visibleProjects.contains(id)
    }

    // MARK: - Chat (expanded, replaces tasks)

    private var chatSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header with back button
            HStack {
                Button(action: { isChatExpanded = false }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.caption)
                        Text("Tasks")
                            .font(.caption)
                    }
                    .foregroundColor(theme.textSecondary)
                }
                .buttonStyle(.plain)

                Spacer()

                Text("Chat")
                    .font(.caption)
                    .fontWeight(.semibold)

                Spacer()

                // Clear chat
                if !appState.chatMessages.isEmpty {
                    Button(action: { appState.chatMessages.removeAll() }) {
                        Image(systemName: "trash")
                            .font(.caption)
                            .foregroundColor(theme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Scrollable message list
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(appState.chatMessages) { msg in
                            HStack(alignment: .top, spacing: 6) {
                                if msg.role == .user {
                                    Spacer(minLength: 40)
                                    Text(msg.content)
                                        .font(.caption)
                                        .padding(8)
                                        .background(theme.accent.opacity(0.3))
                                        .foregroundColor(theme.text)
                                        .cornerRadius(8)
                                } else {
                                    Text(msg.content)
                                        .font(.caption)
                                        .padding(8)
                                        .background(Color.white.opacity(0.1))
                                        .foregroundColor(theme.text)
                                        .cornerRadius(8)
                                    Spacer(minLength: 40)
                                }
                            }
                            .id(msg.id)
                        }
                    }
                    .padding(.horizontal, 4)
                }
                .onChange(of: appState.chatMessages.count) { _ in
                    if let last = appState.chatMessages.last {
                        withAnimation {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }
            .frame(height: 200)

            // Input
            HStack {
                ZStack(alignment: .leading) {
                    if chatInput.isEmpty {
                        Text("Ask about your day...")
                            .font(.caption)
                            .foregroundColor(theme.textSecondary.opacity(0.7))
                    }
                    TextField("", text: $chatInput)
                        .textFieldStyle(.plain)
                        .font(.caption)
                        .foregroundColor(theme.text)
                        .onSubmit { sendChat() }
                }

                Button(action: sendChat) {
                    Image(systemName: "arrow.up.circle.fill")
                        .foregroundColor(chatInput.isEmpty ? theme.textSecondary : theme.accent)
                }
                .buttonStyle(.plain)
                .disabled(chatInput.isEmpty)
            }
            .padding(8)
            .background(Color.white.opacity(0.15))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(theme.accent.opacity(0.3), lineWidth: 1)
            )
            .cornerRadius(8)
        }
        .padding()
    }

    // MARK: - Chat Input Bar (collapsed, below tasks)

    private var chatInputBar: some View {
        HStack {
            ZStack(alignment: .leading) {
                if chatInput.isEmpty {
                    Text("Ask about your day...")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary.opacity(0.7))
                }
                TextField("", text: $chatInput)
                    .textFieldStyle(.plain)
                    .font(.caption)
                    .foregroundColor(theme.text)
                    .onSubmit { sendChatAndExpand() }
            }

            Button(action: sendChatAndExpand) {
                Image(systemName: "arrow.up.circle.fill")
                    .foregroundColor(chatInput.isEmpty ? theme.textSecondary : theme.accent)
            }
            .buttonStyle(.plain)
            .disabled(chatInput.isEmpty)
        }
        .padding(8)
        .background(Color.white.opacity(0.15))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(theme.accent.opacity(0.3), lineWidth: 1)
        )
        .cornerRadius(8)
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    // MARK: - Actions

    private var actionsSection: some View {
        HStack {
            Button(action: {
                if let appDelegate = NSApplication.shared.delegate as? AppDelegate {
                    appDelegate.closePopover()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    openWindow(id: "stats")
                    NSApp.activate(ignoringOtherApps: true)
                }
            }) {
                Label("Stats", systemImage: "chart.bar")
                    .font(.caption)
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: openSettingsWindow) {
                Label("Settings", systemImage: "gear")
                    .font(.caption)
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: { NSApplication.shared.terminate(nil) }) {
                Label("Quit", systemImage: "power")
                    .font(.caption)
                    .foregroundColor(.red)
            }
            .buttonStyle(.plain)
        }
        .padding()
    }

    // MARK: - Helpers

    private func openSettingsWindow() {
        // Close the popover first
        if let appDelegate = NSApplication.shared.delegate as? AppDelegate {
            appDelegate.closePopover()
        }

        // Open settings using SwiftUI environment
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            openSettings()

            // Bring app and settings window to front
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                NSApp.activate(ignoringOtherApps: true)
                for window in NSApp.windows {
                    if window.title.contains("Settings") || window.identifier?.rawValue.contains("settings") == true {
                        window.makeKeyAndOrderFront(nil)
                        window.orderFrontRegardless()
                        break
                    }
                }
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = Int(seconds) / 60 % 60
        let secs = Int(seconds) % 60

        if hours > 0 {
            return String(format: "%dh %02dm", hours, minutes)
        } else if minutes > 0 {
            return String(format: "%dm %02ds", minutes, secs)
        } else {
            return String(format: "%ds", secs)
        }
    }

    private func sendChat() {
        guard !chatInput.isEmpty else { return }
        let query = chatInput
        chatInput = ""
        appState.sendChatQuery(query)
    }

    private func sendChatAndExpand() {
        guard !chatInput.isEmpty else { return }
        let query = chatInput
        chatInput = ""
        isChatExpanded = true
        appState.sendChatQuery(query)
    }

}

// MARK: - Stat Box

struct StatBox: View {
    let title: String
    let value: String
    let icon: String
    let theme: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
                Text(title)
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
            }

            Text(value)
                .font(.headline)
                .monospacedDigit()
                .foregroundColor(theme.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.white.opacity(0.15))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(theme.accent.opacity(0.4), lineWidth: 1.5)
        )
        .cornerRadius(8)
    }
}

// MARK: - Start Session Sheet

struct StartSessionSheet: View {
    @EnvironmentObject var appState: AppState
    @Binding var isPresented: Bool
    @StateObject private var themeManager = ThemeManager.shared

    @State private var taskName: String = ""
    @State private var selectedPresetIndex: Int? = nil
    @State private var selectedApps: Set<String> = []
    @State private var duration: Int = 25
    @State private var noTimeLimit: Bool = false
    @State private var searchText: String = ""
    @State private var showingAddApp: Bool = false
    @State private var newAppName: String = ""
    @State private var forceFullScreen: Bool = false

    // Custom apps stored in UserDefaults
    @AppStorage("customAllowedApps") private var customAppsData: Data = Data()

    var theme: Theme { themeManager.current }

    // Custom apps decoded from storage
    private var customApps: [String] {
        (try? JSONDecoder().decode([String].self, from: customAppsData)) ?? []
    }

    private func saveCustomApps(_ apps: [String]) {
        customAppsData = (try? JSONEncoder().encode(apps)) ?? Data()
    }

    // All available apps organized by category
    static let builtInApps: [(category: String, apps: [String])] = [
        ("AI & Dev", ["Claude", "ChatGPT", "Cursor", "Xcode", "Warp", "Terminal"]),
        ("Browser", ["Dia", "Arc", "Safari", "Chrome", "Firefox"]),
        ("Communication", ["Slack", "Discord", "Messages", "Beeper", "Zoom"]),
        ("Productivity", ["Roam", "Granola", "Obsidian", "Notion", "Notes", "Calmly Writer"]),
        ("Media", ["Spotify", "Kindle", "YouTube"]),
        ("Utilities", ["Monologue", "Finder", "Preview", "Windows App"]),
    ]

    // Combined apps with custom apps added
    private var availableApps: [(category: String, apps: [String])] {
        var apps = Self.builtInApps
        if !customApps.isEmpty {
            apps.append(("Custom", customApps))
        }
        return apps
    }

    // Filtered apps based on search
    private var filteredApps: [(category: String, apps: [String])] {
        guard !searchText.isEmpty else { return availableApps }
        let search = searchText.lowercased()
        return availableApps.compactMap { category in
            let filtered = category.apps.filter { $0.lowercased().contains(search) }
            return filtered.isEmpty ? nil : (category.category, filtered)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Text("Start Focus Session")
                    .font(.headline)
                Spacer()
                Button(action: { isPresented = false }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(theme.textSecondary)
                }
                .buttonStyle(.plain)
            }

            // Task name
            ZStack(alignment: .leading) {
                if taskName.isEmpty {
                    Text("What are you working on?")
                        .foregroundColor(.white.opacity(0.6))
                }
                TextField("", text: $taskName)
                    .textFieldStyle(.plain)
                    .foregroundColor(.white)
            }
            .padding(8)
            .background(Color.white.opacity(0.15))
            .cornerRadius(8)

            // Templates
            VStack(alignment: .leading, spacing: 6) {
                Text("Templates")
                    .font(.caption)
                    .foregroundColor(theme.textSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(FocusSession.presets.indices, id: \.self) { index in
                            let preset = FocusSession.presets[index]
                            Button(action: {
                                selectedPresetIndex = index
                                taskName = preset.name
                                selectedApps = Set(preset.apps)
                                if let dur = preset.duration {
                                    duration = Int(dur / 60)
                                    noTimeLimit = false
                                } else {
                                    noTimeLimit = true
                                }
                            }) {
                                Text(preset.name)
                                    .font(.caption)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(selectedPresetIndex == index ? theme.accent : Color.white.opacity(0.15))
                                    .foregroundColor(selectedPresetIndex == index ? .white : theme.text)
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Horizontal layout: Apps on left, Settings on right
            HStack(alignment: .top, spacing: 16) {
                // LEFT: App selection
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Allowed apps (\(selectedApps.count))")
                            .font(.caption)
                            .foregroundColor(theme.textSecondary)
                        Spacer()
                        Button(action: { showingAddApp.toggle() }) {
                            Image(systemName: "plus.circle")
                                .foregroundColor(theme.accent)
                        }
                        .buttonStyle(.plain)
                    }

                    // Search
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.white.opacity(0.7))
                            .font(.caption)
                        ZStack(alignment: .leading) {
                            if searchText.isEmpty {
                                Text("Search...")
                                    .font(.caption)
                                    .foregroundColor(.white.opacity(0.5))
                            }
                            TextField("", text: $searchText)
                                .textFieldStyle(.plain)
                                .font(.caption)
                                .foregroundColor(.white)
                        }
                    }
                    .padding(6)
                    .background(Color.white.opacity(0.15))
                    .cornerRadius(6)

                    // Add custom app
                    if showingAddApp {
                        HStack {
                            TextField("App name", text: $newAppName)
                                .textFieldStyle(.plain)
                                .font(.caption)
                                .foregroundColor(.white)
                                .padding(4)
                                .background(Color.white.opacity(0.15))
                                .cornerRadius(4)
                            Button("Add") { addCustomApp() }
                                .font(.caption)
                                .disabled(newAppName.isEmpty)
                        }
                    }

                    // App list
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(filteredApps, id: \.category) { category in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(category.category)
                                        .font(.caption2)
                                        .foregroundColor(theme.textSecondary)
                                        .textCase(.uppercase)

                                    FlowLayout(spacing: 4) {
                                        ForEach(category.apps, id: \.self) { app in
                                            if category.category == "Custom" {
                                                CustomAppChip(
                                                    app: app,
                                                    isSelected: selectedApps.contains(app),
                                                    theme: theme,
                                                    onToggle: { toggleApp(app) },
                                                    onRemove: { removeCustomApp(app) }
                                                )
                                            } else {
                                                AppToggleChip(
                                                    app: app,
                                                    isSelected: selectedApps.contains(app),
                                                    theme: theme
                                                ) { toggleApp(app) }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .frame(width: 280)

                // RIGHT: Duration & Start
                VStack(alignment: .leading, spacing: 16) {
                    // Duration
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Duration")
                            .font(.caption)
                            .foregroundColor(theme.textSecondary)

                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                ForEach([15, 25, 45], id: \.self) { mins in
                                    Button(action: { duration = mins; noTimeLimit = false }) {
                                        Text("\(mins)m")
                                            .font(.caption)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                            .background(duration == mins && !noTimeLimit ? theme.accent : Color.white.opacity(0.15))
                                            .foregroundColor(duration == mins && !noTimeLimit ? .white : theme.text)
                                            .cornerRadius(8)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            HStack(spacing: 8) {
                                ForEach([60, 90], id: \.self) { mins in
                                    Button(action: { duration = mins; noTimeLimit = false }) {
                                        Text("\(mins)m")
                                            .font(.caption)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                            .background(duration == mins && !noTimeLimit ? theme.accent : Color.white.opacity(0.15))
                                            .foregroundColor(duration == mins && !noTimeLimit ? .white : theme.text)
                                            .cornerRadius(8)
                                    }
                                    .buttonStyle(.plain)
                                }
                                Button(action: { noTimeLimit = true }) {
                                    Text("∞")
                                        .font(.caption)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(noTimeLimit ? theme.accent : Color.white.opacity(0.15))
                                        .foregroundColor(noTimeLimit ? .white : theme.text)
                                        .cornerRadius(8)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Force Full Screen toggle
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(isOn: $forceFullScreen) {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.up.left.and.arrow.down.right")
                                    .font(.caption)
                                Text("Force Full Screen")
                                    .font(.caption)
                            }
                        }
                        .toggleStyle(SwitchToggleStyle(tint: theme.accent))

                        if forceFullScreen {
                            Text("Nudge if you leave full screen")
                                .font(.caption2)
                                .foregroundColor(theme.textSecondary)
                        }
                    }

                    Spacer()

                    // Start button
                    Button(action: startSession) {
                        HStack {
                            Image(systemName: "play.fill")
                            Text("Start Session")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(theme.accent)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
                .frame(width: 160)
            }
        }
        .padding()
        .frame(width: 520, height: 420)
        .background(sheetBackground)
        .foregroundColor(theme.text)
    }

    private func toggleApp(_ app: String) {
        if selectedApps.contains(app) {
            selectedApps.remove(app)
        } else {
            selectedApps.insert(app)
        }
        selectedPresetIndex = nil
    }

    @ViewBuilder
    private var sheetBackground: some View {
        if let gradientColors = theme.gradientColors {
            LinearGradient(
                colors: gradientColors.map { $0.opacity(0.95) },
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            theme.background
        }
    }

    private func addCustomApp() {
        guard !newAppName.isEmpty else { return }
        var apps = customApps
        if !apps.contains(newAppName) {
            apps.append(newAppName)
            saveCustomApps(apps)
            selectedApps.insert(newAppName) // Auto-select the new app
        }
        newAppName = ""
        showingAddApp = false
        searchText = ""
    }

    private func removeCustomApp(_ app: String) {
        var apps = customApps
        apps.removeAll { $0 == app }
        saveCustomApps(apps)
        selectedApps.remove(app)
    }

    private func startSession() {
        let sessionDuration: TimeInterval? = noTimeLimit ? nil : TimeInterval(duration * 60)
        let finalTaskName = taskName.isEmpty ? "Focus Session" : taskName

        // Always include alwaysAllowed apps
        var apps = Array(selectedApps)
        if apps.isEmpty {
            apps = ["Claude", "Dia", "Warp", "Terminal"]
        }
        // Add always-allowed apps
        for app in FocusSession.alwaysAllowed {
            if !apps.contains(app) {
                apps.append(app)
            }
        }

        appState.startFocusSession(
            taskName: finalTaskName,
            allowedApps: apps,
            duration: sessionDuration,
            forceFullScreen: forceFullScreen
        )

        isPresented = false
    }
}

// MARK: - App Toggle Chip

struct AppToggleChip: View {
    let app: String
    let isSelected: Bool
    let theme: Theme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                }
                Text(app)
                    .font(.caption2)
                    .fontWeight(isSelected ? .semibold : .regular)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(isSelected ? Color.white : Color.white.opacity(0.15))
            .foregroundColor(isSelected ? theme.primary : .white)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.clear : Color.white.opacity(0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Custom App Chip (with remove button)

struct CustomAppChip: View {
    let app: String
    let isSelected: Bool
    let theme: Theme
    let onToggle: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            Button(action: onToggle) {
                HStack(spacing: 4) {
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                    }
                    Text(app)
                        .font(.caption2)
                        .fontWeight(isSelected ? .semibold : .regular)
                }
            }
            .buttonStyle(.plain)

            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(isSelected ? theme.primary.opacity(0.6) : .white.opacity(0.6))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(isSelected ? Color.white : Color.white.opacity(0.15))
        .foregroundColor(isSelected ? theme.primary : .white)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? Color.clear : Color.white.opacity(0.2), lineWidth: 1)
        )
    }
}

// MARK: - Task Edit Row

struct TaskEditRow: View {
    @EnvironmentObject var appState: AppState
    let task: TodoistTask
    let theme: Theme

    @State private var editTitle: String = ""
    @State private var selectedDue: String = ""
    @State private var selectedProjectId: String?

    init(task: TodoistTask, theme: Theme) {
        self.task = task
        self.theme = theme
        _editTitle = State(initialValue: task.title)
        _selectedDue = State(initialValue: Self.currentDueLabel(for: task.due))
        _selectedProjectId = State(initialValue: task.projectId)
    }

    private static func currentDueLabel(for due: Date?) -> String {
        guard let due = due else { return "none" }
        let cal = Calendar.current
        if cal.isDateInToday(due) { return "today" }
        if cal.isDateInTomorrow(due) { return "tomorrow" }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: due)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Editable title
            ZStack(alignment: .leading) {
                if editTitle.isEmpty {
                    Text("Task title...")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.5))
                }
                TextField("", text: $editTitle)
                    .textFieldStyle(.plain)
                    .font(.caption)
                    .foregroundColor(theme.text)
            }
            .padding(6)
            .background(Color.white.opacity(0.15))
            .cornerRadius(6)

            // Project picker + due date
            HStack(spacing: 4) {
                Menu {
                    Button("Inbox") { selectedProjectId = nil }
                    ForEach(TodoistService.shared.projects.filter { $0.name != "Inbox" }) { project in
                        Button(project.name) { selectedProjectId = project.id }
                    }
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: "folder")
                            .font(.system(size: 9))
                        Text(editProjectLabel)
                            .font(.caption2)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.15))
                    .foregroundColor(theme.text)
                    .cornerRadius(4)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Text("Due:")
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)

                ForEach(["today", "tomorrow", "next week", "none"], id: \.self) { option in
                    Button(action: { selectedDue = option }) {
                        Text(option.capitalized)
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(selectedDue == option ? theme.accent : Color.white.opacity(0.15))
                            .foregroundColor(selectedDue == option ? .white : theme.text)
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Save / Cancel
            HStack(spacing: 8) {
                Spacer()

                Button(action: { appState.cancelEditing() }) {
                    Text("Cancel")
                        .font(.caption2)
                        .foregroundColor(theme.textSecondary)
                }
                .buttonStyle(.plain)

                Button(action: saveEdit) {
                    Text("Save")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(theme.accent)
                        .foregroundColor(.white)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(Color.white.opacity(0.15))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(theme.accent.opacity(0.5), lineWidth: 1)
        )
        .cornerRadius(6)
    }

    private var editProjectLabel: String {
        if let pid = selectedProjectId {
            return TodoistService.shared.projectName(for: pid)
        }
        return "Inbox"
    }

    private func saveEdit() {
        let dueString: String? = selectedDue == "none" ? nil : selectedDue
        let clearDue = selectedDue == "none"
        let newTitle = editTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let projectChanged = selectedProjectId != task.projectId

        appState.saveTaskEdit(
            task: task,
            newTitle: newTitle.isEmpty ? task.title : newTitle,
            newDueString: dueString,
            clearDue: clearDue,
            newProjectId: projectChanged ? .some(selectedProjectId) : nil
        )
    }
}

// MARK: - Task Add Row

struct TaskAddRow: View {
    @EnvironmentObject var appState: AppState
    let theme: Theme

    @State private var title: String = ""
    @State private var selectedDue: String = "none"
    @State private var selectedProjectId: String? = nil

    init(theme: Theme, projectId: String?) {
        self.theme = theme
        _selectedProjectId = State(initialValue: projectId)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Title input
            ZStack(alignment: .leading) {
                if title.isEmpty {
                    Text("New task...")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.5))
                }
                TextField("", text: $title, onCommit: saveTask)
                    .textFieldStyle(.plain)
                    .font(.caption)
                    .foregroundColor(theme.text)
            }
            .padding(6)
            .background(Color.white.opacity(0.15))
            .cornerRadius(6)

            // Project picker + due date
            HStack(spacing: 4) {
                // Project picker
                Menu {
                    Button("Inbox") { selectedProjectId = nil }
                    ForEach(TodoistService.shared.projects.filter { $0.name != "Inbox" }) { project in
                        Button(project.name) { selectedProjectId = project.id }
                    }
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: "folder")
                            .font(.system(size: 9))
                        Text(projectLabel)
                            .font(.caption2)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.15))
                    .foregroundColor(theme.text)
                    .cornerRadius(4)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                // Due date quick buttons
                Text("Due:")
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)

                ForEach(["today", "tomorrow", "none"], id: \.self) { option in
                    Button(action: { selectedDue = option }) {
                        Text(option.capitalized)
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(selectedDue == option ? theme.accent : Color.white.opacity(0.15))
                            .foregroundColor(selectedDue == option ? .white : theme.text)
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Add / Cancel
            HStack(spacing: 8) {
                Spacer()

                Button(action: { appState.cancelAddingTask() }) {
                    Text("Cancel")
                        .font(.caption2)
                        .foregroundColor(theme.textSecondary)
                }
                .buttonStyle(.plain)

                Button(action: saveTask) {
                    Text("Add")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(title.trimmingCharacters(in: .whitespaces).isEmpty ? theme.accent.opacity(0.4) : theme.accent)
                        .foregroundColor(.white)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(8)
        .background(Color.white.opacity(0.15))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(theme.accent.opacity(0.5), lineWidth: 1)
        )
        .cornerRadius(6)
    }

    private var projectLabel: String {
        if let pid = selectedProjectId {
            return TodoistService.shared.projectName(for: pid)
        }
        return "Inbox"
    }

    private func saveTask() {
        let dueString: String? = selectedDue == "none" ? nil : selectedDue
        appState.saveNewTask(content: title, projectId: selectedProjectId, dueString: dueString)
    }
}

// MARK: - Task Reorder Drop Delegate

struct TaskReorderDelegate: DropDelegate {
    let targetTask: TodoistTask
    let projectId: String?
    @Binding var draggedTaskId: String?
    let appState: AppState

    func dropEntered(info: DropInfo) {
        guard let draggedId = draggedTaskId, draggedId != targetTask.todoistId else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            appState.moveTaskToPosition(fromId: draggedId, toId: targetTask.todoistId, inProjectId: projectId)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        appState.persistTaskOrder(forProjectId: projectId)
        draggedTaskId = nil
        return true
    }

    func dropExited(info: DropInfo) {
        // No-op - cleanup happens in performDrop
    }

    func validateDrop(info: DropInfo) -> Bool {
        return draggedTaskId != nil
    }
}

// MARK: - Reminder Bell Button

struct ReminderBellButton: View {
    let task: TodoistTask
    let theme: Theme
    @ObservedObject private var reminderService = ReminderService.shared

    private var hasReminder: Bool {
        reminderService.hasActiveReminder(forTaskId: task.todoistId)
    }

    var body: some View {
        Menu {
            Button("15 minutes") {
                reminderService.scheduleReminder(taskId: task.todoistId, taskTitle: task.title, inSeconds: 15 * 60)
            }
            Button("1 hour") {
                reminderService.scheduleReminder(taskId: task.todoistId, taskTitle: task.title, inSeconds: 60 * 60)
            }
            Button("3 hours") {
                reminderService.scheduleReminder(taskId: task.todoistId, taskTitle: task.title, inSeconds: 3 * 60 * 60)
            }
            Button("Tomorrow") {
                let tomorrow9am = Calendar.current.nextDate(
                    after: Date(),
                    matching: DateComponents(hour: 9, minute: 0),
                    matchingPolicy: .nextTime
                ) ?? Date().addingTimeInterval(24 * 60 * 60)
                let interval = tomorrow9am.timeIntervalSinceNow
                reminderService.scheduleReminder(taskId: task.todoistId, taskTitle: task.title, inSeconds: interval)
            }

            if hasReminder {
                Divider()
                Button("Cancel Reminder") {
                    reminderService.cancelReminder(forTaskId: task.todoistId)
                }
            }
        } label: {
            Image(systemName: hasReminder ? "bell.fill" : "bell")
                .font(.system(size: 10))
                .foregroundColor(hasReminder ? .orange : theme.textSecondary.opacity(0.5))
        }
        .menuStyle(.borderlessButton)
        .frame(width: 16, height: 16)
    }
}

// MARK: - Reminder Notification Bubble

struct ReminderBubbleView: View {
    let reminder: TaskReminder
    let theme: Theme
    let onDismiss: () -> Void

    @State private var isPulsing = false
    @State private var appeared = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "bell.fill")
                .font(.system(size: 14))
                .foregroundColor(.orange)
                .scaleEffect(isPulsing ? 1.15 : 1.0)

            VStack(alignment: .leading, spacing: 2) {
                Text("Reminder")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(theme.textSecondary)

                Text(reminder.taskTitle)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(theme.text)
                    .lineLimit(2)
            }

            Spacer()

            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundColor(theme.textSecondary)
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(Color.orange.opacity(0.15))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.orange.opacity(0.4), lineWidth: 1)
        )
        .cornerRadius(8)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : -10)
        .onAppear {
            withAnimation(.spring(response: 0.4)) {
                appeared = true
            }
            // Start pulsing after 30 seconds if not dismissed
            DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }
        }
    }
}

#Preview {
    MenuBarView()
        .environmentObject(AppState.shared)
}
