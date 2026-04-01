---
title: Obsidian To-Do Integration
category: integration-issues
component: FloatingWidget, MenuBarView, ObsidianTaskService
problem_type: feature_implementation
date_solved: 2026-01-02
tags: [obsidian, tasks, integration, swiftui, theme]
severity: enhancement
---

# Obsidian To-Do Integration

## Problem

FlowPoke needed to display task counts and task lists from the user's Obsidian vault, specifically:
- Read tasks from Daily notes (checkbox format: `- [ ]`)
- Read tasks from Projects/Tasks folder (YAML frontmatter format)
- Display task count in floating widget
- Display task list in menu bar popover
- Support all themes (light and dark)

## Symptoms

- No task visibility in FlowPoke
- User had to manually check Obsidian for pending tasks
- No integration between productivity tracking and task management

## Root Cause

FlowPoke had no mechanism to read from the local Obsidian vault. The integration required:
1. A model to represent tasks
2. A service to parse markdown files
3. UI components to display tasks
4. Theme-aware styling for readability

## Solution

### 1. Create Task Model (`Models/ObsidianTask.swift`)

```swift
struct ObsidianTask: Identifiable {
    let id: UUID = UUID()
    let title: String
    let filePath: URL
    let created: Date?
    let due: Date?
    let priority: Priority?
    let project: String?
    let status: Status
    let tags: [String]

    enum Priority: String, CaseIterable {
        case high, medium, low
    }

    enum Status: String, CaseIterable {
        case pending
        case inProgress = "in-progress"
        case completed
    }

    var isOverdue: Bool {
        guard let due = due else { return false }
        return due < Date() && status != .completed
    }
}
```

### 2. Create Task Service (`Services/ObsidianTaskService.swift`)

```swift
class ObsidianTaskService {
    private let vaultPath: URL
    private let taskFolders = ["inbox", "tasks", "bugs"]

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        self.vaultPath = home.appendingPathComponent("Documents/obsidian-vault")
    }

    func fetchTasks() -> [ObsidianTask] {
        var tasks: [ObsidianTask] = []

        // 1. Check YAML task files in Projects/Tasks/
        let tasksPath = vaultPath.appendingPathComponent("Projects/Tasks")
        for folder in taskFolders {
            // Parse YAML frontmatter files
        }

        // 2. Check checkbox tasks in Daily notes
        let dailyPath = vaultPath.appendingPathComponent("Daily")
        // Parse recent daily notes for - [ ] checkboxes

        return tasks.filter { $0.status != .completed }
    }
}
```

### 3. Add to AppState

```swift
// Properties
@Published var todoIntegrationEnabled: Bool = false
@Published var pendingTaskCount: Int = 0
@Published var overdueTaskCount: Int = 0
@Published var hasPendingTasks: Bool = false
@Published var pendingTasks: [ObsidianTask] = []

private let taskService = ObsidianTaskService()

// Refresh method
func refreshTodoStatus() {
    isVaultAccessible = taskService.isVaultAccessible
    guard todoIntegrationEnabled && isVaultAccessible else { return }

    let tasks = taskService.fetchTasks()
    pendingTasks = tasks
    pendingTaskCount = tasks.count
    overdueTaskCount = tasks.filter { $0.isOverdue }.count
    hasPendingTasks = pendingTaskCount > 0
}
```

### 4. Theme-Aware UI (Critical!)

**Problem**: Using `theme.textSecondary` resulted in grey/unreadable text on some themes.

**Solution**: Use `theme.text` for all important text:

```swift
// In MenuBarView tasksSection
Text("\(appState.pendingTaskCount)")
    .font(.caption)
    .fontWeight(.semibold)
    .foregroundColor(theme.text)  // NOT theme.textSecondary

// In FloatingWidgetView
Text("\(appState.pendingTaskCount) tasks")
    .font(.caption2)
    .foregroundColor(theme.text)  // NOT theme.textSecondary
```

### 5. Widget Width Fix

**Problem**: Widget at 260px caused text truncation (ellipses, cut-off numbers).

**Solution**: Widen to 320px in three places:

```swift
// FloatingWidgetView.swift (2 places)
.frame(width: 320, height: 64)

// FloatingPanel.swift (2 places)
let widgetWidth: CGFloat = 320
```

## Files Changed

**New files:**
- `Flowpoke/Models/ObsidianTask.swift`
- `Flowpoke/Services/ObsidianTaskService.swift`

**Modified files:**
- `Flowpoke/App/AppState.swift` - Added todo properties and methods
- `Flowpoke/App/AppDelegate.swift` - Added refresh on startup and timer
- `Flowpoke/Views/FloatingWidgetView.swift` - Added task count, widened to 320px
- `Flowpoke/Views/MenuBarView.swift` - Added tasks section
- `Flowpoke/Views/SettingsView.swift` - Added Integrations toggle
- `Flowpoke/Infrastructure/FloatingPanel.swift` - Updated width constants
- `FlowPoke.xcodeproj/project.pbxproj` - Added new file references

## Prevention Strategies

### 1. Always Use `theme.text` for Important Content
Never use `theme.textSecondary` for content that must be readable on all themes. Reserve it only for truly optional/decorative elements.

### 2. Test All Themes
Light themes (Soft/Cherry Blossom, Sparkle) have dark text colors. Dark themes have light text. Always test both.

### 3. Keep Widget Dimensions Synchronized
The widget width appears in multiple files. Consider extracting to a constant:

```swift
enum WidgetConstants {
    static let width: CGFloat = 320
    static let height: CGFloat = 64
}
```

### 4. Add New Swift Files to Xcode Project
When creating new `.swift` files, they must be added to `project.pbxproj`:
- PBXFileReference section
- PBXGroup children
- PBXBuildFile section

## Verification

1. Enable "Show task count" in Settings > Integrations
2. Verify "Connected" status with task count
3. Check floating widget shows "X tasks"
4. Click menu bar icon - task list should be visible
5. Switch to light theme (Soft) - verify all text readable
6. Switch to dark theme (Violet Hour) - verify all text readable

## Related Documentation

- [Widget Position Monitor Switch](./ui-bugs/widget-position-monitor-switch.md)
- [Mascot Sizing in Widget](./ui-bugs/mascot-sizing-in-widget.md)
- [Floating Widget Fixes](./ui-bugs/floating-widget-fixes-dec-2024.md)
