import Foundation

/// Service for reading and parsing tasks from the user's Obsidian vault
class ObsidianTaskService {
    static let shared = ObsidianTaskService()

    private let vaultPath: URL
    // Main task files in Projects/Tasks/
    private let taskFiles = ["Work.md", "Personal.md"]

    init() {
        // Default to user's vault root
        let home = FileManager.default.homeDirectoryForCurrentUser
        self.vaultPath = home
            .appendingPathComponent("Documents/obsidian-vault")
    }

    init(vaultPath: URL) {
        self.vaultPath = vaultPath
    }

    // MARK: - Task Modification

    /// Mark a task as complete in the vault file
    func markTaskComplete(_ task: ObsidianTask) {
        guard FileManager.default.fileExists(atPath: task.filePath.path) else {
            print("Flowpoke: Cannot find file \(task.filePath.path)")
            return
        }

        guard var content = try? String(contentsOf: task.filePath, encoding: .utf8) else {
            print("Flowpoke: Cannot read file \(task.filePath.path)")
            return
        }

        // Find the unchecked task line and replace with checked version
        // Handle both with and without date suffix: "- [ ] Task" or "- [ ] Task (date)"
        let escapedTitle = NSRegularExpression.escapedPattern(for: task.title)

        // Pattern to match the task line (with optional date suffix and trailing content)
        let pattern = "- \\[ \\] \(escapedTitle)(\\s*\\([^)]*\\))?(.*)$"

        // Today's date for completion
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: Date())

        // Replace with checked version
        if let regex = try? NSRegularExpression(pattern: pattern, options: .anchorsMatchLines) {
            let range = NSRange(content.startIndex..., in: content)
            let replacement = "- [x] \(task.title) (\(today))$2"
            content = regex.stringByReplacingMatches(in: content, range: range, withTemplate: replacement)
        }

        // Write back to file
        do {
            try content.write(to: task.filePath, atomically: true, encoding: .utf8)
            print("Flowpoke: Marked '\(task.title)' as complete in \(task.filePath.lastPathComponent)")
        } catch {
            print("Flowpoke: Failed to write file: \(error)")
        }
    }

    /// Check if the vault path exists and is readable
    var isVaultAccessible: Bool {
        let tasksPath = vaultPath.appendingPathComponent("Projects/Tasks")
        return FileManager.default.fileExists(atPath: tasksPath.path)
    }

    /// Fetch all non-completed tasks from the vault
    /// Only parses Work.md and Personal.md - the source of truth
    func fetchTasks() -> [ObsidianTask] {
        var tasks: [ObsidianTask] = []

        // Parse main task files (Work.md, Personal.md) - these are the source of truth
        let tasksPath = vaultPath.appendingPathComponent("Projects/Tasks")
        for fileName in taskFiles {
            let filePath = tasksPath.appendingPathComponent(fileName)
            let project = fileName.replacingOccurrences(of: ".md", with: "")
            let fileTasks = parseTaskFile(at: filePath, project: project)
            tasks.append(contentsOf: fileTasks)
        }

        return tasks.filter { $0.status != .completed }
    }

    /// Get count of pending (non-completed) tasks
    func fetchTaskCount() -> Int {
        return fetchTasks().count
    }

    /// Get count of overdue tasks
    func fetchOverdueCount() -> Int {
        return fetchTasks().filter { $0.isOverdue }.count
    }

    /// Get count of tasks due today
    func fetchDueTodayCount() -> Int {
        return fetchTasks().filter { $0.isDueToday }.count
    }

    /// Get count of high priority tasks
    func fetchHighPriorityCount() -> Int {
        return fetchTasks().filter { $0.isHighPriority }.count
    }

    // MARK: - Task File Parsing (Work.md, Personal.md format)

    private func parseTaskFile(at url: URL, project: String) -> [ObsidianTask] {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            return []
        }

        var tasks: [ObsidianTask] = []
        let lines = content.components(separatedBy: .newlines)
        var currentSection: String? = nil
        var inActiveSection = false

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Track sections (## Active, ## Completed, ## Backlog)
            if trimmed.hasPrefix("## ") {
                let sectionName = String(trimmed.dropFirst(3))
                inActiveSection = sectionName.lowercased() == "active"
                continue
            }

            // Track subsections (### [[Project]] or ### Category)
            if trimmed.hasPrefix("### ") {
                currentSection = String(trimmed.dropFirst(4))
                    .replacingOccurrences(of: "[[", with: "")
                    .replacingOccurrences(of: "]]", with: "")
                continue
            }

            // Only parse tasks in Active section
            guard inActiveSection else { continue }

            // Match unchecked checkbox: - [ ] Task text (optional date)
            if trimmed.hasPrefix("- [ ] ") {
                let taskText = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                if !taskText.isEmpty {
                    let (title, dueDate) = extractTitleAndDate(from: taskText)
                    let task = ObsidianTask(
                        title: title,
                        filePath: url,
                        created: nil,
                        due: dueDate,
                        priority: nil,
                        project: currentSection ?? project,
                        status: .pending,
                        tags: []
                    )
                    tasks.append(task)
                }
            }
            // Skip checked checkboxes: - [x] Task text (already completed)
        }

        return tasks
    }

    /// Extract title and optional date from task text like "Do thing (Friday 01-17)" or "Do thing (2026-01-17)"
    private func extractTitleAndDate(from text: String) -> (String, Date?) {
        // Pattern: text (date info) or text (day MM-DD)
        let pattern = "\\(([^)]+)\\)\\s*$"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let dateRange = Range(match.range(at: 1), in: text) else {
            return (text, nil)
        }

        let dateString = String(text[dateRange])
        let titleEndIndex = text.index(text.startIndex, offsetBy: match.range.location)
        let title = String(text[..<titleEndIndex]).trimmingCharacters(in: .whitespaces)

        // Try to parse various date formats
        let date = parseFlexibleDate(dateString)
        return (title, date)
    }

    private func parseFlexibleDate(_ string: String) -> Date? {
        let formatter = DateFormatter()

        // Try: 2026-01-17
        formatter.dateFormat = "yyyy-MM-dd"
        if let date = formatter.date(from: string) { return date }

        // Try: Friday 01-17 (assume current year)
        let monthDayPattern = "(\\d{2})-(\\d{2})"
        if let regex = try? NSRegularExpression(pattern: monthDayPattern),
           let match = regex.firstMatch(in: string, range: NSRange(string.startIndex..., in: string)),
           let monthRange = Range(match.range(at: 1), in: string),
           let dayRange = Range(match.range(at: 2), in: string) {
            let month = Int(string[monthRange]) ?? 1
            let day = Int(string[dayRange]) ?? 1
            let year = Calendar.current.component(.year, from: Date())
            var components = DateComponents()
            components.year = year
            components.month = month
            components.day = day
            return Calendar.current.date(from: components)
        }

        return nil
    }

    // MARK: - Checkbox Task Parsing (for Daily notes)

    private func parseCheckboxTasks(at url: URL, project: String) -> [ObsidianTask] {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            return []
        }

        var tasks: [ObsidianTask] = []
        let lines = content.components(separatedBy: .newlines)

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Match unchecked checkbox: - [ ] Task text
            if trimmed.hasPrefix("- [ ] ") {
                let taskText = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                if !taskText.isEmpty {
                    let (title, dueDate) = extractTitleAndDate(from: taskText)
                    let task = ObsidianTask(
                        title: title,
                        filePath: url,
                        created: nil,
                        due: dueDate,
                        priority: nil,
                        project: project,
                        status: .pending,
                        tags: []
                    )
                    tasks.append(task)
                }
            }
            // Skip checked checkboxes: - [x] Task text (already completed)
        }

        return tasks
    }

    // MARK: - YAML Helpers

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
