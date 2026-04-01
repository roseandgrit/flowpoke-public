import Foundation
import AppKit
import Combine

/// Represents a Todoist project (Sync v1 API)
struct TodoistProject: Identifiable, Decodable {
    let id: String
    let name: String
    let color: String?
    let childOrder: Int?
}

/// Response wrapper for Todoist Sync v1 reads
private struct SyncReadResponse: Decodable {
    let items: [TodoistAPITask]?
    let projects: [TodoistProject]?
}

/// Service for integrating with Todoist Sync v1 API
/// Migrated from REST v2 + Sync v9 (both deprecated, 410 Gone) on 2026-02-12
class TodoistService: ObservableObject {
    static let shared = TodoistService()

    @Published var isConnected: Bool = false
    @Published var error: String?
    @Published var projects: [TodoistProject] = []

    private var apiKey: String? {
        // File token takes priority (workaround for sandbox cfprefsd caching stale values)
        let tokenFile = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".flowpoke-todoist-token")
        if let fileKey = try? String(contentsOf: tokenFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines), !fileKey.isEmpty {
            return fileKey
        }
        // Fall back to UserDefaults (Settings UI writes here)
        return UserDefaults.standard.string(forKey: "todoistApiKey")
    }

    private let syncURL = "https://api.todoist.com/api/v1/sync"

    private init() {
        checkConnection()
        fetchProjects()
    }

    // MARK: - Form Encoding Helper

    /// Encode key-value pairs as application/x-www-form-urlencoded body data
    private func formEncodedBody(_ params: [(String, String)]) -> Data? {
        var components = URLComponents()
        components.queryItems = params.map { URLQueryItem(name: $0.0, value: $0.1) }
        return components.percentEncodedQuery?.data(using: .utf8)
    }

    // MARK: - Sync v1 Command Helper

    /// Execute a write command via Todoist Sync v1 API
    private func syncCommand(type: String, args: [String: Any], tempId: String? = nil, completion: ((Bool) -> Void)? = nil) {
        guard let key = apiKey, !key.isEmpty else {
            completion?(false)
            return
        }
        guard let url = URL(string: syncURL) else {
            completion?(false)
            return
        }

        var cmd: [String: Any] = [
            "type": type,
            "uuid": UUID().uuidString,
            "args": args
        ]
        if let tempId = tempId {
            cmd["temp_id"] = tempId
        }

        guard let commandsData = try? JSONSerialization.data(withJSONObject: [cmd]),
              let commandsString = String(data: commandsData, encoding: .utf8) else {
            completion?(false)
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = formEncodedBody([("commands", commandsString)])

        URLSession.shared.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                guard let data = data, error == nil,
                      let httpResponse = response as? HTTPURLResponse,
                      httpResponse.statusCode == 200 else {
                    completion?(false)
                    return
                }

                // Check sync_status for command success
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let syncStatus = json["sync_status"] as? [String: Any] {
                    for (_, status) in syncStatus {
                        if let str = status as? String, str == "ok" {
                            completion?(true)
                            return
                        }
                    }
                }
                // If 200 but no explicit sync_status, assume success
                completion?(true)
            }
        }.resume()
    }

    // MARK: - Projects

    /// Fetch all projects from Todoist via Sync v1
    func fetchProjects(completion: (() -> Void)? = nil) {
        guard let key = apiKey, !key.isEmpty else {
            completion?()
            return
        }
        guard let url = URL(string: syncURL) else {
            completion?()
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = formEncodedBody([
            ("sync_token", "*"),
            ("resource_types", "[\"projects\"]")
        ])

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            DispatchQueue.main.async {
                guard let data = data, error == nil, statusCode == 200 else {
                    completion?()
                    return
                }
                do {
                    let decoder = JSONDecoder()
                    decoder.keyDecodingStrategy = .convertFromSnakeCase
                    let syncResponse = try decoder.decode(SyncReadResponse.self, from: data)
                    self?.projects = syncResponse.projects ?? []
                } catch {
                    print("Flowpoke: Failed to parse projects - \(error)")
                }
                completion?()
            }
        }.resume()
    }

    /// Get project name by ID
    func projectName(for projectId: String?) -> String {
        guard let projectId = projectId else { return "No Project" }
        return projects.first { $0.id == projectId }?.name ?? "Unknown"
    }

    // MARK: - Connection

    /// Check if API key is set and valid
    func checkConnection() {
        guard let key = apiKey, !key.isEmpty else {
            isConnected = false
            return
        }
        isConnected = true
    }

    /// Set the API key
    func setApiKey(_ key: String) {
        if key.isEmpty {
            UserDefaults.standard.removeObject(forKey: "todoistApiKey")
            isConnected = false
        } else {
            UserDefaults.standard.set(key, forKey: "todoistApiKey")
            isConnected = true
            error = nil
        }
    }

    /// Clear the API key (disconnect)
    func disconnect() {
        UserDefaults.standard.removeObject(forKey: "todoistApiKey")
        isConnected = false
        print("Flowpoke: Todoist disconnected")
    }

    var isApiConnected: Bool {
        guard let key = apiKey, !key.isEmpty else { return false }
        return true
    }

    // MARK: - Fetch Tasks

    /// Fetch active tasks from Todoist via Sync v1
    func fetchTasks(completion: @escaping ([TodoistTask]) -> Void) {
        guard let key = apiKey, !key.isEmpty else {
            completion([])
            return
        }
        guard let url = URL(string: syncURL) else {
            completion([])
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = formEncodedBody([
            ("sync_token", "*"),
            ("resource_types", "[\"items\"]")
        ])

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            DispatchQueue.main.async {
                if let error = error {
                    self?.error = error.localizedDescription
                    completion([])
                    return
                }

                guard let data = data, statusCode == 200 else {
                    completion([])
                    return
                }

                do {
                    let decoder = JSONDecoder()
                    decoder.keyDecodingStrategy = .convertFromSnakeCase

                    let syncResponse = try decoder.decode(SyncReadResponse.self, from: data)
                    let allItems = syncResponse.items ?? []

                    // Filter: unchecked and not deleted
                    let activeItems = allItems.filter { !($0.checked ?? false) && !($0.isDeleted ?? false) }
                    let tasks = activeItems.map { TodoistTask(from: $0) }

                    self?.error = nil
                    completion(tasks)
                } catch {
                    self?.error = "Failed to parse tasks: \(error.localizedDescription)"
                    print("Flowpoke: Todoist Sync v1 parse error - \(error)")
                    completion([])
                }
            }
        }.resume()
    }

    /// Synchronous wrapper for compatibility with existing code
    func fetchTasksSync() -> [TodoistTask] {
        guard let key = apiKey, !key.isEmpty else { return [] }
        guard let url = URL(string: syncURL) else { return [] }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = formEncodedBody([
            ("sync_token", "*"),
            ("resource_types", "[\"items\"]")
        ])

        let semaphore = DispatchSemaphore(value: 0)
        var result: [TodoistTask] = []

        URLSession.shared.dataTask(with: request) { data, response, error in
            defer { semaphore.signal() }

            guard let data = data, error == nil else { return }

            do {
                let decoder = JSONDecoder()
                decoder.keyDecodingStrategy = .convertFromSnakeCase

                let syncResponse = try decoder.decode(SyncReadResponse.self, from: data)
                let activeItems = (syncResponse.items ?? []).filter { !($0.checked ?? false) && !($0.isDeleted ?? false) }
                result = activeItems.map { TodoistTask(from: $0) }
            } catch {
                print("Flowpoke: Todoist Sync v1 parse error - \(error)")
            }
        }.resume()

        _ = semaphore.wait(timeout: .now() + 5)
        return result
    }

    // MARK: - Complete Task

    /// Mark a task as complete in Todoist via item_close command
    func completeTask(_ task: TodoistTask, completion: ((Bool) -> Void)? = nil) {
        syncCommand(type: "item_close", args: ["id": task.todoistId]) { success in
            if success {
                print("Flowpoke: Completed task '\(task.title)' in Todoist")
            } else {
                print("Flowpoke: Failed to complete task '\(task.title)'")
            }
            completion?(success)
        }
    }

    // MARK: - Update Task

    /// Update a task's title and/or due date in Todoist via item_update command
    func updateTask(_ task: TodoistTask, newContent: String?, newDueString: String?, clearDue: Bool = false, completion: ((Bool) -> Void)? = nil) {
        var args: [String: Any] = ["id": task.todoistId]

        if let newContent = newContent, !newContent.isEmpty {
            args["content"] = newContent
        }
        if clearDue {
            args["due"] = NSNull()
        } else if let newDueString = newDueString {
            args["due"] = ["string": newDueString]
        }

        guard args.count > 1 else {
            completion?(true) // Nothing to update (only "id" present)
            return
        }

        syncCommand(type: "item_update", args: args) { success in
            if success {
                print("Flowpoke: Updated task '\(task.title)' in Todoist")
            } else {
                print("Flowpoke: Failed to update task '\(task.title)'")
            }
            completion?(success)
        }
    }

    /// Move a task to a different project via item_move command
    func moveTask(_ task: TodoistTask, toProjectId: String?, completion: ((Bool) -> Void)? = nil) {
        var args: [String: Any] = ["id": task.todoistId]
        if let toProjectId = toProjectId {
            args["project_id"] = toProjectId
        }

        syncCommand(type: "item_move", args: args) { success in
            if success {
                print("Flowpoke: Moved task '\(task.title)' to project \(toProjectId ?? "Inbox")")
            } else {
                print("Flowpoke: Failed to move task '\(task.title)'")
            }
            completion?(success)
        }
    }

    // MARK: - Add Task

    /// Create a new task in Todoist via item_add command
    func addTask(content: String, projectId: String? = nil, dueString: String? = nil, priority: Int = 1, completion: ((Bool) -> Void)? = nil) {
        var args: [String: Any] = ["content": content]

        if let projectId = projectId {
            args["project_id"] = projectId
        }
        if let dueString = dueString, !dueString.isEmpty {
            args["due"] = ["string": dueString]
        }
        if priority > 1 {
            args["priority"] = priority
        }

        let tempId = UUID().uuidString
        syncCommand(type: "item_add", args: args, tempId: tempId) { success in
            if success {
                print("Flowpoke: Added task '\(content)' to Todoist")
            } else {
                print("Flowpoke: Failed to add task '\(content)'")
            }
            completion?(success)
        }
    }

    // MARK: - Reorder Tasks (Sync v1)

    /// Reorder tasks within a project using Todoist Sync v1 item_reorder command
    func reorderTasks(_ items: [(id: String, order: Int)], completion: ((Bool) -> Void)? = nil) {
        let itemsArray = items.map { ["id": $0.id, "child_order": $0.order] as [String: Any] }
        syncCommand(type: "item_reorder", args: ["items": itemsArray]) { success in
            if success {
                print("Flowpoke: Task order synced to Todoist")
            } else {
                print("Flowpoke: Failed to reorder tasks")
            }
            completion?(success)
        }
    }

    // MARK: - Open in Todoist

    /// Open the Todoist app or web
    func openTodoist() {
        // Try app first
        if let appURL = URL(string: "todoist://") {
            if NSWorkspace.shared.open(appURL) {
                return
            }
        }
        // Fall back to web
        if let webURL = URL(string: "https://todoist.com/app") {
            NSWorkspace.shared.open(webURL)
        }
    }
}
