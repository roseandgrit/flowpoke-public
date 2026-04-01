import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var themeManager = ThemeManager.shared

    var theme: Theme { themeManager.current }

    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gear")
                }

            AppearanceSettingsView()
                .tabItem {
                    Label("Appearance", systemImage: "paintbrush")
                }

            FocusSettingsView()
                .tabItem {
                    Label("Focus", systemImage: "target")
                }

            IntegrationsSettingsView()
                .tabItem {
                    Label("Integrations", systemImage: "link")
                }

            DataSettingsView()
                .tabItem {
                    Label("Data", systemImage: "externaldrive")
                }
        }
        .frame(width: 500, height: 400)
    }
}

// MARK: - General Settings

struct GeneralSettingsView: View {
    @StateObject private var launchService = LaunchAtLoginService.shared
    @AppStorage("showInDock") private var showInDock = false
    @AppStorage("defaultSessionDuration") private var defaultSessionDuration = 25
    @AppStorage("dailyGoalMinutes") private var dailyGoalMinutes = 240

    var body: some View {
        Form {
            Section("Startup") {
                Toggle("Launch at login", isOn: Binding(
                    get: { launchService.isEnabled },
                    set: { launchService.setEnabled($0) }
                ))

                if let error = launchService.error {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.orange)
                }

                Toggle("Show in Dock", isOn: $showInDock)
                    .onChange(of: showInDock) { _, newValue in
                        NSApp.setActivationPolicy(newValue ? .regular : .accessory)
                    }
            }

            Section("Daily Goal") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Focus goal")
                        Spacer()
                        Text(formatGoal(dailyGoalMinutes))
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }

                    Slider(
                        value: Binding(
                            get: { Double(dailyGoalMinutes) },
                            set: { dailyGoalMinutes = Int($0) }
                        ),
                        in: 60...480,
                        step: 30
                    )

                    Text("Track your daily focus time and celebrate when you hit your goal.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Section("Defaults") {
                Picker("Default session duration", selection: $defaultSessionDuration) {
                    Text("15 minutes").tag(15)
                    Text("25 minutes").tag(25)
                    Text("45 minutes").tag(45)
                    Text("60 minutes").tag(60)
                    Text("No limit").tag(0)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func formatGoal(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        if mins == 0 {
            return "\(hours)h"
        } else {
            return "\(hours)h \(mins)m"
        }
    }
}

// MARK: - Appearance Settings

struct AppearanceSettingsView: View {
    @StateObject private var themeManager = ThemeManager.shared
    @AppStorage("showFloatingWidget") private var showFloatingWidget = true
    @AppStorage("widgetOpacity") private var widgetOpacity = 0.95

    var body: some View {
        Form {
            Section("Theme") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 12) {
                    ForEach(Theme.allThemes) { theme in
                        ThemePreviewCard(theme: theme, isSelected: theme.id == themeManager.current.id)
                            .onTapGesture {
                                themeManager.setTheme(theme)
                            }
                    }
                }
            }

            Section("Widget") {
                Toggle("Show floating widget", isOn: $showFloatingWidget)

                if showFloatingWidget {
                    HStack {
                        Text("Widget opacity")
                        Slider(value: $widgetOpacity, in: 0.5...1.0)
                            .onChange(of: widgetOpacity) { _, newValue in
                                print("Flowpoke: Slider changed to \(Int(newValue * 100))%")
                                NotificationCenter.default.post(
                                    name: .widgetOpacityChanged,
                                    object: nil,
                                    userInfo: ["opacity": newValue]
                                )
                            }
                        Text("\(Int(widgetOpacity * 100))%")
                            .monospacedDigit()
                            .frame(width: 40)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct ThemePreviewCard: View {
    let theme: Theme
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    theme.gradientColors != nil
                        ? AnyShapeStyle(LinearGradient(colors: theme.gradientColors!, startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(theme.background)
                )
                .frame(height: 60)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 3)
                )

            HStack {
                Text(theme.emoji)
                Text(theme.name)
                    .font(.caption)
            }
        }
        .padding(8)
        .background(isSelected ? Color.accentColor.opacity(0.1) : Color.clear)
        .cornerRadius(12)
    }
}

// MARK: - Focus Settings

struct FocusSettingsView: View {
    @EnvironmentObject var appState: AppState
    @AppStorage("breakDurationMinutes") private var breakDurationMinutes = 5
    @AppStorage("alertSecondDelaySeconds") private var alertSecondDelaySeconds = 30
    @AppStorage("alertThirdDelayMinutes") private var alertThirdDelayMinutes = 2

    @State private var alwaysAllowedApps: [String] = FocusSession.alwaysAllowed
    @State private var newAppName: String = ""
    @State private var showingAddApp: Bool = false

    var body: some View {
        Form {
            Section("Alert Escalation") {
                Text("Alerts escalate if you stay on a distraction app:")
                    .font(.caption)
                    .foregroundColor(.secondary)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "1.circle.fill")
                            .foregroundColor(.orange.opacity(0.8))
                        Text("First alert")
                        Spacer()
                        Text("Instant")
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        Image(systemName: "2.circle.fill")
                            .foregroundColor(.orange)
                        Text("Second alert")
                        Spacer()
                        Picker("", selection: $alertSecondDelaySeconds) {
                            Text("15s").tag(15)
                            Text("30s").tag(30)
                            Text("45s").tag(45)
                            Text("60s").tag(60)
                        }
                        .labelsHidden()
                        .frame(width: 80)
                    }

                    HStack {
                        Image(systemName: "3.circle.fill")
                            .foregroundColor(.red)
                        Text("Third alert")
                        Spacer()
                        Picker("", selection: $alertThirdDelayMinutes) {
                            Text("1 min").tag(1)
                            Text("2 min").tag(2)
                            Text("5 min").tag(5)
                            Text("10 min").tag(10)
                        }
                        .labelsHidden()
                        .frame(width: 80)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Break Duration") {
                Picker("When you take a break", selection: $breakDurationMinutes) {
                    Text("2 minutes").tag(2)
                    Text("5 minutes").tag(5)
                    Text("10 minutes").tag(10)
                    Text("15 minutes").tag(15)
                    Text("30 minutes").tag(30)
                }

                Text("Alerts pause during your break.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section("Always Allowed Apps") {
                Text("These apps are never flagged as distractions, regardless of focus mode.")
                    .font(.caption)
                    .foregroundColor(.secondary)

                ForEach(alwaysAllowedApps, id: \.self) { app in
                    HStack {
                        Text(app)
                        Spacer()
                        Button(action: { removeAlwaysAllowedApp(app) }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack {
                    TextField("Add app name...", text: $newAppName)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { addAlwaysAllowedApp() }

                    Button("Add") { addAlwaysAllowedApp() }
                        .disabled(newAppName.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                Button("Reset to Defaults") {
                    alwaysAllowedApps = FocusSession.defaultAlwaysAllowed
                    FocusSession.alwaysAllowed = alwaysAllowedApps
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .onChange(of: breakDurationMinutes) { _, newValue in
            appState.breakDurationMinutes = newValue
            appState.saveSettings()
        }
        .onChange(of: alertSecondDelaySeconds) { _, newValue in
            appState.alertSecondDelaySeconds = newValue
            appState.saveSettings()
        }
        .onChange(of: alertThirdDelayMinutes) { _, newValue in
            appState.alertThirdDelayMinutes = newValue
            appState.saveSettings()
        }
    }

    private func addAlwaysAllowedApp() {
        let name = newAppName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !alwaysAllowedApps.contains(name) else { return }
        alwaysAllowedApps.append(name)
        FocusSession.alwaysAllowed = alwaysAllowedApps
        newAppName = ""
    }

    private func removeAlwaysAllowedApp(_ app: String) {
        alwaysAllowedApps.removeAll { $0 == app }
        FocusSession.alwaysAllowed = alwaysAllowedApps
    }
}

// MARK: - Integrations Settings

struct IntegrationsSettingsView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var calendarService = CalendarService.shared
    @AppStorage("todoistApiKey") private var todoistApiKey = ""

    var body: some View {
        Form {
            Section("Calendar") {
                if calendarService.isConnected {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("Connected")

                        Spacer()

                        Button("Disconnect") {
                            calendarService.disconnect()
                        }
                    }

                    if !calendarService.todayEvents.isEmpty {
                        Text("\(calendarService.todayEvents.count) events today")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        // Show which calendars
                        let calendarNames = Set(calendarService.todayEvents.map { $0.calendarName })
                        Text("From: \(calendarNames.joined(separator: ", "))")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }

                    Button("Refresh Events") {
                        Task {
                            await calendarService.fetchTodayEvents()
                        }
                    }
                    .font(.caption)
                } else {
                    Button("Connect Calendar") {
                        calendarService.requestAccess()
                    }

                    if let error = calendarService.error {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }

                Text("Reads from your macOS Calendar app (includes Google, iCloud, etc.)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section("To-Do Integration") {
                Toggle("Show task count", isOn: Binding(
                    get: { appState.todoIntegrationEnabled },
                    set: { newValue in
                        appState.todoIntegrationEnabled = newValue
                        appState.saveSettings()
                        appState.refreshTodoStatus()
                    }
                ))

                if appState.todoIntegrationEnabled {
                    Picker("Source", selection: Binding(
                        get: { appState.taskSource },
                        set: { newValue in
                            appState.taskSource = newValue
                            appState.saveSettings()
                            appState.refreshTodoStatus()
                        }
                    )) {
                        Text("Todoist").tag(TaskSource.todoist)
                        Text("Obsidian").tag(TaskSource.obsidian)
                    }
                    .pickerStyle(.segmented)

                    // Todoist configuration
                    if appState.taskSource == .todoist {
                        SecureField("Todoist API Key", text: $todoistApiKey)
                            .textFieldStyle(.roundedBorder)
                            .onChange(of: todoistApiKey) { _, newValue in
                                TodoistService.shared.setApiKey(newValue)
                                appState.refreshTodoStatus()
                            }

                        if appState.isTodoistConnected {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                                Text("Connected")

                                Spacer()

                                if appState.hasPendingTasks {
                                    Text("\(appState.pendingTaskCount) tasks")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    if appState.overdueTaskCount > 0 {
                                        Text("(\(appState.overdueTaskCount) overdue)")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                    }
                                }
                            }

                            HStack {
                                Button("Open Todoist") {
                                    appState.openTasks()
                                }
                                .font(.caption)

                                Button("Refresh") {
                                    appState.refreshTodoStatus()
                                }
                                .font(.caption)
                            }
                        } else if !todoistApiKey.isEmpty {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text("Invalid API key")
                                    .foregroundColor(.orange)
                            }
                        }

                        Text("Get your API key from Todoist Settings → Integrations → Developer")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    // Obsidian configuration
                    if appState.taskSource == .obsidian {
                        if appState.isVaultAccessible {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                                Text("Connected")

                                Spacer()

                                if appState.hasPendingTasks {
                                    Text("\(appState.pendingTaskCount) tasks")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    if appState.overdueTaskCount > 0 {
                                        Text("(\(appState.overdueTaskCount) overdue)")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                    }
                                }
                            }

                            HStack {
                                Button("Open in Obsidian") {
                                    appState.openTasks()
                                }
                                .font(.caption)

                                Button("Refresh") {
                                    appState.refreshTodoStatus()
                                }
                                .font(.caption)
                            }
                        } else {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text("Vault not found")
                                    .foregroundColor(.orange)
                            }

                            Text("Expected at: ~/Documents/obsidian-vault/Projects/Tasks/")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }

        }
        .formStyle(.grouped)
        .padding()
    }
}

// MARK: - Data Settings

struct DataSettingsView: View {
    @State private var showingClearConfirmation = false
    @State private var exportStatus: String?
    @State private var clearStatus: String?

    var body: some View {
        Form {
            Section("Export") {
                Button("Export Activity Data...") {
                    exportActivityData()
                }

                Text("Export your activity data as CSV.")
                    .font(.caption)
                    .foregroundColor(.secondary)

                if let status = exportStatus {
                    Text(status)
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }

            Section("Privacy") {
                Button("Clear All Data", role: .destructive) {
                    showingClearConfirmation = true
                }

                Text("Permanently delete all activity logs and session history.")
                    .font(.caption)
                    .foregroundColor(.secondary)

                if let status = clearStatus {
                    Text(status)
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }

            Section("About") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text("1.0.0")
                        .foregroundColor(.secondary)
                }

                HStack {
                    Text("Data Location")
                    Spacer()
                    Text("~/Library/Application Support/Flowpoke")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .confirmationDialog("Clear All Data?", isPresented: $showingClearConfirmation) {
            Button("Clear All Data", role: .destructive) {
                DatabaseService.shared.clearAllData()
                clearStatus = "All data cleared."
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently delete all your activity logs and session history. This cannot be undone.")
        }
    }

    private func exportActivityData() {
        let csv = DatabaseService.shared.exportActivityCSV()

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "flowpoke-activity-\(formattedDate()).csv"
        panel.title = "Export Activity Data"

        if panel.runModal() == .OK, let url = panel.url {
            do {
                try csv.write(to: url, atomically: true, encoding: .utf8)
                exportStatus = "Exported to \(url.lastPathComponent)"
            } catch {
                exportStatus = "Export failed: \(error.localizedDescription)"
            }
        }
    }

    private func formattedDate() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: Date())
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppState.shared)
}
