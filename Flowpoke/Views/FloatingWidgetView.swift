import SwiftUI
import Combine
import UniformTypeIdentifiers

/// Floating widget that expands in place when clicked
struct FloatingWidgetView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var themeManager = ThemeManager.shared
    @ObservedObject private var reminderService = ReminderService.shared
    @AppStorage("dailyGoalMinutes") private var dailyGoalMinutes: Int = 240
    @AppStorage("blobOnlyMode") private var blobOnlyMode: Bool = false
    @AppStorage("widgetOpacity") private var widgetOpacity: Double = 0.95
    @State private var isExpanded: Bool = false
    @State private var totalSeconds: Int = 0
    @State private var showCelebration: Bool = false
    @State private var hasShownCelebrationToday: Bool = false
    @State private var draggedTaskId: String? = nil

    var theme: Theme { themeManager.current }

    private var goalProgress: Double {
        let goalSeconds = dailyGoalMinutes * 60
        guard goalSeconds > 0 else { return 0 }
        return min(1.0, Double(totalSeconds) / Double(goalSeconds))
    }

    private var goalAchieved: Bool {
        totalSeconds >= (dailyGoalMinutes * 60)
    }

    // Dynamic height based on expanded state and content
    private var widgetHeight: CGFloat {
        if !isExpanded {
            return blobOnlyMode ? 180 : 74  // Blob: 84*1.95=164 max angry scale + glow. Normal: 56*1.25=70 + padding
        }
        // Base expanded height
        var height: CGFloat = 280
        // Add height for tasks section if showing (scrollable, fixed height)
        if appState.isTodoistConnected && appState.hasPendingTasks {
            height += 280  // Project chips + scrollable list
        }
        // Add height for reminder bubbles
        let reminderCount = reminderService.firedUnacknowledged.count
        if reminderCount > 0 {
            height += CGFloat(reminderCount) * 60 + 10  // ~60px per bubble + divider
        }
        return height
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Fully transparent background for the entire frame
            Color.clear

            if blobOnlyMode && !isExpanded {
                // Orb blob mode - centered in container so angry scale doesn't clip top/bottom
                OrbMascotView(size: 84)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(celebrationOverlay)
                    .contentShape(Circle())
                    .opacity(widgetOpacity)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            isExpanded.toggle()
                        }
                        notifyPanelSizeChange()
                    }
            } else {
                // Normal widget (collapsed or expanded)
                VStack(spacing: 0) {
                    collapsedContent
                        .onTapGesture {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                isExpanded.toggle()
                            }
                            notifyPanelSizeChange()
                        }

                    if isExpanded {
                        expandedContent
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .background(
                    backgroundView.opacity(widgetOpacity)
                        .clipShape(RoundedRectangle(cornerRadius: theme.cornerRadius))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: theme.cornerRadius)
                        .stroke(theme.primary.opacity(0.3), lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: theme.cornerRadius))
                .shadow(color: theme.primary.opacity(0.3), radius: theme.shadowRadius, x: 0, y: 4)
            }
        }
        .frame(width: 320, height: widgetHeight)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isExpanded)
        .contextMenu {
            Button(blobOnlyMode ? "Show Full Widget" : "Blob Only Mode") {
                blobOnlyMode.toggle()
            }
            Divider()
            Button("Open Settings") {
                openSettings()
            }
        }
        .onAppear {
            loadTodayTime()
            checkForCelebration()
            // Refresh Todoist tasks
            appState.refreshTodoStatus()
            // Notify panel of initial height so frame matches content
            notifyPanelSizeChange()
        }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
            loadTodayTime()
            checkForCelebration()
        }
    }

    private func notifyPanelSizeChange() {
        // Notify the panel to resize
        NotificationCenter.default.post(
            name: .widgetExpandedChanged,
            object: nil,
            userInfo: ["expanded": isExpanded, "height": widgetHeight]
        )
    }

    private func openSettings() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }

    // MARK: - Blob Only Content

    // blobOnlyContent removed - OrbMascotView is used directly in blob mode

    // MARK: - Collapsed Content

    private var collapsedContent: some View {
        HStack(spacing: 10) {
            // Orb mascot
            OrbMascotView(size: 56)

            // Timer + progress
            VStack(alignment: .leading, spacing: 2) {
                // Time display - show session countdown if active, otherwise daily total
                if let session = appState.currentSession, session.duration != nil {
                    // Active focus session with duration - show countdown
                    Text(formatSessionTime(appState.sessionTimeRemaining))
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)
                } else {
                    // No active session - show 0 (matches menu bar behavior)
                    Text("0")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(theme.text)
                }

                // Progress bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.white.opacity(0.15))
                            .frame(height: 4)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(goalAchieved ? Color.green : theme.accent)
                            .frame(width: geo.size.width * goalProgress, height: 4)
                            .animation(.easeInOut(duration: 0.3), value: goalProgress)
                    }
                }
                .frame(height: 4)
            }
            .frame(width: 70)

            // Current app indicator
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)

                    Text(appState.currentApp.isEmpty ? "Ready" : appState.currentApp)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(theme.text)
                        .lineLimit(1)
                }

                if appState.isDistracted {
                    Text("distracted")
                        .font(.caption2)
                        .foregroundColor(.orange)
                } else if goalAchieved {
                    Text("goal reached!")
                        .font(.caption2)
                        .foregroundColor(.green)
                } else if appState.isTodoistConnected && appState.hasPendingTasks {
                    // Task count indicator
                    Button(action: { appState.openTasks() }) {
                        HStack(spacing: 3) {
                            if appState.overdueTaskCount > 0 {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.caption2)
                                    .foregroundColor(.orange)
                                Text("\(appState.overdueTaskCount) overdue")
                                    .font(.caption2)
                                    .foregroundColor(.orange)
                            } else {
                                Image(systemName: "checklist")
                                    .font(.caption2)
                                    .foregroundColor(theme.text)
                                Text("\(appState.pendingTaskCount) tasks")
                                    .font(.caption2)
                                    .foregroundColor(theme.text)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer()

            // Expand/collapse indicator
            Image(systemName: isExpanded ? "chevron.up.circle.fill" : "chevron.down.circle.fill")
                .font(.system(size: 20))
                .foregroundColor(theme.textSecondary)
                .frame(width: 32, height: 32)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(width: 320, height: 74)
        .overlay(celebrationOverlay)
    }

    // MARK: - Expanded Content

    private var expandedContent: some View {
        VStack(spacing: 12) {
            Divider()
                .background(Color.white.opacity(0.2))

            // Quick session buttons
            VStack(alignment: .leading, spacing: 8) {
                Text("Quick Focus")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(theme.text.opacity(0.7))

                HStack(spacing: 8) {
                    ForEach(Array(FocusSession.presets.prefix(4).enumerated()), id: \.offset) { index, preset in
                        Button(action: {
                            startPresetSession(name: preset.name, apps: preset.apps, duration: preset.duration)
                        }) {
                            VStack(spacing: 4) {
                                Text(presetEmoji(for: preset.name))
                                    .font(.title3)
                                Text(preset.name)
                                    .font(.caption2)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.white.opacity(0.15))
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(theme.text)
                    }
                }
            }

            // Active session controls (if in session)
            if appState.currentSession != nil {
                Divider()
                    .background(Color.white.opacity(0.2))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(appState.currentSession?.taskName ?? "Focus")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(theme.text)

                        if appState.isDistracted {
                            Text("Distracted for \(formatSeconds(Int(appState.distractionDuration)))")
                                .font(.caption)
                                .foregroundColor(.orange)
                        } else {
                            Text("In focus")
                                .font(.caption)
                                .foregroundColor(.green)
                        }
                    }

                    Spacer()

                    Button(action: {
                        appState.endFocusSession()
                    }) {
                        Text("End")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.red.opacity(0.8))
                            .foregroundColor(.white)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Tasks section (if Todoist is connected)
            if appState.isTodoistConnected && appState.hasPendingTasks {
                Divider()
                    .background(Color.white.opacity(0.2))

                tasksSection
            }

            // Fired reminder bubbles
            if !reminderService.firedUnacknowledged.isEmpty {
                Divider()
                    .background(Color.white.opacity(0.2))

                ForEach(reminderService.firedUnacknowledged) { reminder in
                    ReminderBubbleView(
                        reminder: reminder,
                        theme: theme,
                        onDismiss: {
                            withAnimation(.easeOut(duration: 0.2)) {
                                reminderService.acknowledge(reminderId: reminder.id)
                            }
                        }
                    )
                }
            }

            // Today's stats
            Divider()
                .background(Color.white.opacity(0.2))

            HStack(spacing: 16) {
                widgetStatBox(title: "Focus", value: formatDuration(Int(appState.todayFocusTime)), color: .green)
                widgetStatBox(title: "Distracted", value: formatDuration(Int(appState.todayDistractionTime)), color: .orange)
                widgetStatBox(title: "Total", value: formatDuration(totalSeconds), color: theme.accent)
            }

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
    }

    // MARK: - Tasks Section

    @ViewBuilder
    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Tasks")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(theme.text.opacity(0.7))

                Spacer()

                Button(action: { appState.startAddingTask() }) {
                    Image(systemName: "plus")
                        .font(.caption2)
                        .foregroundColor(theme.text.opacity(0.6))
                }
                .buttonStyle(.plain)

                Button(action: { appState.refreshTodoStatus() }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption2)
                        .foregroundColor(theme.text.opacity(0.6))
                }
                .buttonStyle(.plain)

                Button(action: { appState.openTasks() }) {
                    Text("Open")
                        .font(.caption2)
                        .foregroundColor(theme.accent)
                }
                .buttonStyle(.plain)
            }

            // Project filter chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    Button(action: { appState.showAllProjects() }) {
                        Text("All")
                            .font(.caption2)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(appState.allProjectsVisible ? theme.accent : Color.white.opacity(0.15))
                            .foregroundColor(appState.allProjectsVisible ? .white : theme.text)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)

                    ForEach(appState.tasksByProject, id: \.projectId) { group in
                        Button(action: { appState.toggleProject(group.projectId) }) {
                            Text("\(group.project) (\(group.tasks.count))")
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(projectIsVisible(group.projectId) ? theme.accent : Color.white.opacity(0.15))
                                .foregroundColor(projectIsVisible(group.projectId) ? .white : theme.text)
                                .cornerRadius(6)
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

            // Scrollable task list - wrapped in WindowDragDisabled so onDrag
            // reorders tasks instead of moving the whole widget
            WindowDragDisabled {
                ThemedScrollView(.vertical, theme: theme) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(appState.tasksByProject.filter { projectIsVisible($0.projectId) }, id: \.project) { group in
                            // Project header
                            Text(group.project)
                                .font(.caption2)
                                .fontWeight(.semibold)
                                .foregroundColor(theme.text.opacity(0.5))
                                .padding(.top, 4)

                            // Tasks
                            ForEach(group.tasks, id: \.todoistId) { task in
                                if appState.editingTaskId == task.todoistId {
                                    TaskEditRow(task: task, theme: theme)
                                        .environmentObject(appState)
                                } else {
                                    taskRow(task)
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
                .frame(height: 180)
                .environmentObject(appState)
            }
            .frame(height: 180)
        }
    }

    private func projectIsVisible(_ projectId: String?) -> Bool {
        if appState.allProjectsVisible { return true }
        let id = projectId ?? "none"
        return appState.visibleProjects.contains(id)
    }

    @ViewBuilder
    private func taskRow(_ task: TodoistTask) -> some View {
        HStack(spacing: 6) {
            // Drag handle
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 8))
                .foregroundColor(theme.textSecondary.opacity(0.4))
                .frame(width: 12, height: 16)

            // Priority indicator
            Circle()
                .fill(task.isOverdue ? Color.red : priorityColor(task.priority))
                .frame(width: 6, height: 6)

            Text(task.title)
                .font(.caption)
                .foregroundColor(theme.text)
                .lineLimit(1)

            Spacer()

            // Reminder bell
            ReminderBellButton(task: task, theme: theme)

            // Complete button
            Button(action: {
                TodoistService.shared.completeTask(task) { success in
                    if success {
                        appState.refreshTodoStatus()
                    }
                }
            }) {
                Image(systemName: "checkmark.circle")
                    .font(.caption)
                    .foregroundColor(theme.text.opacity(0.6))
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(Color.white.opacity(0.15))
        .cornerRadius(6)
    }

    private func priorityColor(_ priority: TodoistTask.Priority) -> Color {
        switch priority {
        case .urgent: return .red      // p1 (highest)
        case .high: return .orange     // p2
        case .medium: return .blue     // p3
        case .normal: return .gray     // p4 (lowest)
        }
    }

    private func startPresetSession(name: String, apps: [String], duration: TimeInterval?) {
        appState.startFocusSession(
            taskName: name,
            allowedApps: apps,
            duration: duration,
            forceFullScreen: false
        )
        // Collapse after starting
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            isExpanded = false
        }
        notifyPanelSizeChange()
    }

    private func presetEmoji(for name: String) -> String {
        switch name {
        case "Deep Work": return "🎯"
        case "Writing": return "✍️"
        case "Coding": return "💻"
        case "Meetings": return "📅"
        case "Communication": return "💬"
        case "Research": return "🔍"
        case "Reading": return "📚"
        default: return "⏱️"
        }
    }

    private func formatSeconds(_ seconds: Int) -> String {
        if seconds < 60 {
            return "\(seconds)s"
        } else {
            return "\(seconds / 60)m \(seconds % 60)s"
        }
    }

    @ViewBuilder
    private func widgetStatBox(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(color)

            Text(title)
                .font(.caption2)
                .foregroundColor(theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.15))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(theme.accent.opacity(0.4), lineWidth: 1.5)
        )
        .cornerRadius(8)
    }

    // MARK: - Celebration

    @ViewBuilder
    private var celebrationOverlay: some View {
        if showCelebration {
            CelebrationView()
                .allowsHitTesting(false)
        }
    }

    private func checkForCelebration() {
        // Check if goal just achieved and we haven't celebrated today
        let todayKey = "celebratedGoal_\(dateKey)"
        let alreadyCelebrated = UserDefaults.standard.bool(forKey: todayKey)

        if goalAchieved && !alreadyCelebrated && !hasShownCelebrationToday {
            hasShownCelebrationToday = true
            UserDefaults.standard.set(true, forKey: todayKey)

            // Show celebration
            withAnimation {
                showCelebration = true
            }

            // Hide after 3 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                withAnimation {
                    showCelebration = false
                }
            }
        }
    }

    private var dateKey: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    // MARK: - Status Color

    private var statusColor: Color {
        if appState.isDistracted {
            return .orange
        } else if appState.currentSession != nil {
            return .green
        } else {
            return theme.accent
        }
    }

    // MARK: - Background

    @ViewBuilder
    private var blobOnlyBackground: some View {
        // Always show background (removes black border issue)
        backgroundView
    }

    @ViewBuilder
    private var backgroundView: some View {
        if theme.blurRadius > 0 {
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                .overlay(theme.surface)
        } else if let gradientColors = theme.gradientColors {
            LinearGradient(
                colors: gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .opacity(0.95)
        } else {
            theme.background
        }
    }

    // MARK: - Helpers

    private func loadTodayTime() {
        let usage = DatabaseService.shared.getAppUsageForDate(Date())
        totalSeconds = usage.reduce(0) { $0 + $1.seconds }
    }

    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60

        if hours > 0 {
            return String(format: "%d:%02d", hours, minutes)
        } else {
            return String(format: "%dm", minutes)
        }
    }

    private func formatSessionTime(_ timeInterval: TimeInterval) -> String {
        let totalSeconds = Int(timeInterval)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
}

// MARK: - Visual Effect Blur (for Glass theme)

struct VisualEffectBlur: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

// MARK: - Celebration View

struct CelebrationView: View {
    @State private var particles: [CelebrationParticle] = []

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(particles) { particle in
                    Circle()
                        .fill(particle.color)
                        .frame(width: particle.size, height: particle.size)
                        .position(particle.position)
                        .opacity(particle.opacity)
                }
            }
            .onAppear {
                createParticles(in: geometry.size)
                animateParticles()
            }
        }
    }

    private func createParticles(in size: CGSize) {
        let colors: [Color] = [.purple, .pink, .yellow, .green, .blue, .orange]
        particles = (0..<20).map { _ in
            CelebrationParticle(
                color: colors.randomElement()!,
                size: CGFloat.random(in: 4...8),
                position: CGPoint(
                    x: CGFloat.random(in: 0...size.width),
                    y: size.height + 10
                ),
                targetY: CGFloat.random(in: -20...size.height * 0.3),
                opacity: 1.0
            )
        }
    }

    private func animateParticles() {
        for i in particles.indices {
            withAnimation(.easeOut(duration: Double.random(in: 1.5...2.5))) {
                particles[i].position.y = particles[i].targetY
                particles[i].position.x += CGFloat.random(in: -30...30)
            }

            withAnimation(.easeIn(duration: 0.5).delay(2.0)) {
                particles[i].opacity = 0
            }
        }
    }
}

struct CelebrationParticle: Identifiable {
    let id = UUID()
    let color: Color
    let size: CGFloat
    var position: CGPoint
    let targetY: CGFloat
    var opacity: Double
}

// MARK: - Preview

#Preview {
    FloatingWidgetView()
        .environmentObject(AppState.shared)
}
