# feat: To-Do List Integration for FlowPoke

## Overview

Add a to-do list integration that reads from an existing Obsidian vault task system. FlowPoke will display pending task counts in the menu bar and floating widget.

## Problem Statement / Motivation

FlowPoke currently tracks:
- Active app/window (what you're doing now)
- Focus sessions (what you should be doing)
- Calendar meetings (when you're unavailable)

**Missing**: Awareness of pending tasks from the existing Personal Assistant task system.

**User Value**:
- Quick visibility into task load without opening Obsidian
- Gentle reminder that tasks exist
- Uses the SAME task system already in place (no new apps to manage)

## Proposed Solution

Add a **To-Do Integration** feature that:
1. Reads task files from Obsidian vault (`~/Documents/obsidian-vault/Projects/Tasks/`)
2. Parses YAML frontmatter to get status, due dates, priorities
3. Displays task count/status in menu bar and floating widget
4. Clicking opens Obsidian to the task folder

### Status Display Approach

**Recommendation**: To-do status is **additive/informational** - it doesn't replace existing statuses but adds a badge/indicator.

```
Menu Bar: [Focus Icon] + [Badge: "3"] = Focusing with 3 tasks pending
Widget: Current status + "3 tasks pending" text line
```

## Technical Approach

### Data Source

**Location:** `~/Documents/obsidian-vault/Projects/Tasks/`
```
Tasks/
├── inbox/    - Quick captures (count these)
├── tasks/    - Active tasks (count these)
├── ideas/    - For later (don't count)
└── bugs/     - Things to fix (count these)
```

**Task File Format:**
```yaml
---
type: task
created: 2025-12-29
due: 2025-12-30
priority: high
project: PlotMatch
status: in-progress  # or: pending, completed
tags: [dev, urgent]
---
```

### Architecture

```
┌─────────────────────────────────────────────────────────┐
│                      AppState                           │
│  + @Published var hasPendingTasks: Bool                │
│  + @Published var pendingTaskCount: Int                │
│  + @Published var overdueTaskCount: Int                │
│  + @Published var todoIntegrationEnabled: Bool         │
└─────────────────────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│              ObsidianTaskService                        │
│  - vaultPath: String                                   │
│  - taskFolders: [inbox, tasks, bugs]                   │
│  func fetchTaskCount() -> Int                          │
│  func fetchOverdueCount() -> Int                       │
│  func parseTaskFile(url: URL) -> Task?                 │
└─────────────────────────────────────────────────────────┘
                           │
                           ▼
              ┌────────────────────────┐
              │  FileManager + YAML    │
              │  (read .md files)      │
              └────────────────────────┘
```

### Implementation

**Single Phase**: Obsidian vault integration (simple, local files, no external APIs)

**Files to Create/Modify**:

1. **Models/ObsidianTask.swift** (new)
```swift
struct ObsidianTask {
    let title: String
    let filePath: URL
    let created: Date?
    let due: Date?
    let priority: Priority?
    let project: String?
    let status: Status
    let tags: [String]

    enum Priority: String {
        case high, medium, low
    }

    enum Status: String {
        case pending, inProgress = "in-progress", completed
    }

    var isOverdue: Bool {
        guard let due = due else { return false }
        return due < Date() && status != .completed
    }
}
```

2. **Services/ObsidianTaskService.swift** (new)
```swift
import Foundation

class ObsidianTaskService {
    private let vaultPath: URL
    private let taskFolders = ["inbox", "tasks", "bugs"]  // Skip "ideas"

    init() {
        // Default to user's vault
        let home = FileManager.default.homeDirectoryForCurrentUser
        self.vaultPath = home
            .appendingPathComponent("Documents/obsidian-vault/Projects/Tasks")
    }

    func fetchTasks() -> [ObsidianTask] {
        var tasks: [ObsidianTask] = []

        for folder in taskFolders {
            let folderURL = vaultPath.appendingPathComponent(folder)
            guard let files = try? FileManager.default.contentsOfDirectory(
                at: folderURL,
                includingPropertiesForKeys: nil
            ) else { continue }

            for file in files where file.pathExtension == "md" {
                if let task = parseTaskFile(at: file) {
                    tasks.append(task)
                }
            }
        }

        return tasks.filter { $0.status != .completed }
    }

    func fetchTaskCount() -> Int {
        return fetchTasks().count
    }

    func fetchOverdueCount() -> Int {
        return fetchTasks().filter { $0.isOverdue }.count
    }

    private func parseTaskFile(at url: URL) -> ObsidianTask? {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            return nil
        }

        // Extract YAML frontmatter between --- markers
        let components = content.components(separatedBy: "---")
        guard components.count >= 3 else { return nil }

        let yaml = components[1]

        // Parse YAML fields
        let status = extractYAMLValue(yaml, key: "status") ?? "pending"
        let priority = extractYAMLValue(yaml, key: "priority")
        let due = extractYAMLDate(yaml, key: "due")
        let project = extractYAMLValue(yaml, key: "project")

        // Get title from first # heading or filename
        let body = components[2...].joined(separator: "---")
        let title = extractTitle(from: body) ?? url.deletingPathExtension().lastPathComponent

        return ObsidianTask(
            title: title,
            filePath: url,
            created: extractYAMLDate(yaml, key: "created"),
            due: due,
            priority: priority.flatMap { ObsidianTask.Priority(rawValue: $0) },
            project: project,
            status: ObsidianTask.Status(rawValue: status) ?? .pending,
            tags: extractYAMLArray(yaml, key: "tags")
        )
    }

    private func extractYAMLValue(_ yaml: String, key: String) -> String? {
        let pattern = "\(key):\\s*(.+)"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: yaml, range: NSRange(yaml.startIndex..., in: yaml)),
              let range = Range(match.range(at: 1), in: yaml) else {
            return nil
        }
        return String(yaml[range]).trimmingCharacters(in: .whitespaces)
    }

    private func extractYAMLDate(_ yaml: String, key: String) -> Date? {
        guard let value = extractYAMLValue(yaml, key: key) else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: value)
    }

    private func extractYAMLArray(_ yaml: String, key: String) -> [String] {
        guard let value = extractYAMLValue(yaml, key: key) else { return [] }
        // Handle [tag1, tag2] format
        let cleaned = value.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        return cleaned.split(separator: ",").map {
            String($0).trimmingCharacters(in: .whitespaces)
        }
    }

    private func extractTitle(from body: String) -> String? {
        let lines = body.components(separatedBy: .newlines)
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("# ") {
                return String(trimmed.dropFirst(2))
            }
        }
        return nil
    }
}
```

3. **App/AppState.swift** (modify)
```swift
// Add to AppState
@Published var todoIntegrationEnabled: Bool = false
@Published var pendingTaskCount: Int = 0
@Published var overdueTaskCount: Int = 0
@Published var hasPendingTasks: Bool = false

private let taskService = ObsidianTaskService()

func refreshTodoStatus() {
    guard todoIntegrationEnabled else { return }

    pendingTaskCount = taskService.fetchTaskCount()
    overdueTaskCount = taskService.fetchOverdueCount()
    hasPendingTasks = pendingTaskCount > 0
}
```

4. **App/AppDelegate.swift** (modify)
   - Add todo refresh to monitoring loop (every 60 seconds)
   - Update `updateMenuBarIcon()` to show badge
   - Add click handler to open Obsidian vault

5. **Views/FloatingWidgetView.swift** (modify)
   - Add task count display line: "3 tasks pending" or "2 overdue"

6. **Views/SettingsView.swift** (modify)
   - Add toggle for to-do integration
   - Optional: vault path customization

**Success Criteria**:
- [ ] Task count reads from Obsidian vault files
- [ ] Parses YAML frontmatter correctly
- [ ] Shows count in menu bar as badge
- [ ] Shows count in floating widget
- [ ] Highlights overdue tasks (different color/icon)
- [ ] Clicking opens Obsidian to Tasks folder
- [ ] Updates every 60 seconds

### ERD: State Changes

```mermaid
erDiagram
    AppState ||--|| ObsidianTaskService : "uses"
    ObsidianTaskService ||--o{ ObsidianTask : "parses"

    AppState {
        bool todoIntegrationEnabled
        int pendingTaskCount
        int overdueTaskCount
        bool hasPendingTasks
    }

    ObsidianTask {
        string title
        URL filePath
        Date due
        Priority priority
        Status status
        string project
    }
```

## Acceptance Criteria

### Functional Requirements

- [ ] User can enable/disable to-do integration in Settings
- [ ] Task count reads from `~/Documents/obsidian-vault/Projects/Tasks/`
- [ ] Parses YAML frontmatter (status, due, priority, project)
- [ ] Task count displays in menu bar (badge on existing icon)
- [ ] Task count displays in floating widget ("X tasks pending")
- [ ] Overdue tasks highlighted differently (red badge or warning icon)
- [ ] Clicking task indicator opens Obsidian to Tasks folder
- [ ] Status updates every 60 seconds

### Non-Functional Requirements

- [ ] File reading is async/non-blocking
- [ ] Handles missing folders gracefully
- [ ] Handles malformed YAML gracefully (skip bad files)
- [ ] Minimal CPU usage (only scan when needed)

### Edge Cases

- [ ] Vault path doesn't exist - show "Configure vault path" in settings
- [ ] No task files - hide badge, show "No pending tasks"
- [ ] 100+ tasks - show "99+" badge
- [ ] File locked by Obsidian - retry or skip

## UI Mockups

### Menu Bar States

```
Normal (no tasks):     [●] 2h 15m
With tasks:            [●]³ 2h 15m    (superscript badge)
With overdue:          [●]³ 2h 15m    (red badge)
Many tasks:            [●]⁹⁹⁺ 2h 15m
```

### Floating Widget Addition

```
┌─────────────────────────┐
│  ● Safari              │  <- Current app
│  ━━━━━━━━━━━━━━        │  <- Progress bar
│  2h 15m today          │  <- Time tracked
│  3 tasks pending       │  <- NEW: Task count
└─────────────────────────┘

# If overdue:
┌─────────────────────────┐
│  ● Safari              │
│  ━━━━━━━━━━━━━━        │
│  2h 15m today          │
│  ⚠️ 2 overdue, 3 total  │  <- Warning state
└─────────────────────────┘
```

### Settings > Integrations Tab

```
┌─────────────────────────────────────────┐
│  Integrations                           │
├─────────────────────────────────────────┤
│  📅 Calendar                    [✓]     │
│     Connected to iCloud Calendar        │
│                                         │
│  ☑️ To-Do List                  [✓]     │
│     Source: Obsidian vault              │
│     Path: ~/Documents/.../Tasks/        │
│     Status: 5 tasks (2 overdue)         │
│     [Open in Obsidian]                  │
└─────────────────────────────────────────┘
```

## Dependencies & Prerequisites

- macOS 13.0+ (for MenuBarExtra)
- Obsidian vault at expected path (or configurable)
- Task files with YAML frontmatter

## Risk Analysis & Mitigation

| Risk | Impact | Mitigation |
|------|--------|------------|
| Vault path wrong | No tasks shown | Settings UI to configure path |
| Files locked | Can't read | Retry after short delay |
| Many files (100+) | Slow scanning | Cache results, scan in background |
| YAML parsing errors | Crash | Try/catch, skip malformed files |

## References

### Internal References
- `obsidian-vault/.claude/agents/task-manager.md` - Task file format spec
- `Flowpoke/App/AppState.swift` - State management integration point
- `Flowpoke/App/AppDelegate.swift:updateMenuBarIcon()` - Menu bar update logic

### Vault Structure
- `~/Documents/obsidian-vault/Projects/Tasks/inbox/` - Quick captures
- `~/Documents/obsidian-vault/Projects/Tasks/tasks/` - Active tasks
- `~/Documents/obsidian-vault/Projects/Tasks/bugs/` - Things to fix
- `~/Documents/obsidian-vault/Projects/Tasks/ideas/` - Skip (not actionable)

---

## Simplification Benefits

**Why Obsidian vault instead of external apps:**

| Approach | Complexity | Auth Required | Works Offline | Same System |
|----------|------------|---------------|---------------|-------------|
| Apple Reminders | Medium | System permission | Yes | No |
| Todoist | High | OAuth token | No | No |
| Things 3 | Medium | AppleScript permission | Yes | No |
| **Obsidian vault** | **Low** | **None** | **Yes** | **Yes** |

- No OAuth flows
- No API rate limits
- No permission dialogs
- Uses existing task system
- Single source of truth

---

*Plan created: 2026-01-02*
*Updated to use Obsidian vault instead of external task managers*
