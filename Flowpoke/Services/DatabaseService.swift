import Foundation
import SQLite3

// SQLITE_TRANSIENT tells SQLite to copy string data immediately,
// preventing use-after-free when Swift temporaries are deallocated.
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// SQLite database service for storing activity and session data
class DatabaseService {
    static let shared = DatabaseService()

    private var db: OpaquePointer?
    private let dbPath: String
    private let queue = DispatchQueue(label: "com.flowpoke.database", qos: .utility)

    private init() {
        // Store in Application Support
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let flowpokeDir = appSupport.appendingPathComponent("Flowpoke", isDirectory: true)

        // Create directory if needed
        try? FileManager.default.createDirectory(at: flowpokeDir, withIntermediateDirectories: true)

        dbPath = flowpokeDir.appendingPathComponent("flowpoke.db").path

        openDatabase()
        createTables()
        repairIfNeeded()
    }

    deinit {
        sqlite3_close(db)
    }

    // MARK: - Database Setup

    private func openDatabase() {
        if sqlite3_open(dbPath, &db) != SQLITE_OK {
            print("Error opening database: \(String(cString: sqlite3_errmsg(db)))")
            return
        }

        // WAL mode: crash-safe for pkill -9 deploys, better concurrent read/write
        executeSQL("PRAGMA journal_mode=WAL;")
    }

    /// Check integrity on startup and rebuild indexes if corrupted
    private func repairIfNeeded() {
        var statement: OpaquePointer?
        let sql = "PRAGMA integrity_check;"

        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return }

        var isCorrupt = false
        while sqlite3_step(statement) == SQLITE_ROW {
            if let result = sqlite3_column_text(statement, 0) {
                let msg = String(cString: result)
                if msg != "ok" {
                    isCorrupt = true
                    print("[FlowPoke DB] Corruption detected: \(msg)")
                }
            }
        }
        sqlite3_finalize(statement)

        if isCorrupt {
            print("[FlowPoke DB] Rebuilding indexes...")
            executeSQL("REINDEX;")
        }
    }

    private func createTables() {
        let createActivityTable = """
        CREATE TABLE IF NOT EXISTS activity (
            id TEXT PRIMARY KEY,
            timestamp TEXT NOT NULL,
            app_name TEXT NOT NULL,
            window_title TEXT,
            duration_seconds INTEGER NOT NULL,
            category TEXT,
            session_id TEXT
        );
        """

        let createSessionsTable = """
        CREATE TABLE IF NOT EXISTS sessions (
            id TEXT PRIMARY KEY,
            task_name TEXT NOT NULL,
            start_time TEXT NOT NULL,
            end_time TEXT,
            allowed_apps TEXT,
            duration INTEGER,
            status TEXT NOT NULL
        );
        """

        let createDailySummariesTable = """
        CREATE TABLE IF NOT EXISTS daily_summaries (
            date TEXT PRIMARY KEY,
            summary_json TEXT NOT NULL,
            generated_at TEXT NOT NULL
        );
        """

        let createCategoriesTable = """
        CREATE TABLE IF NOT EXISTS app_categories (
            app_name TEXT PRIMARY KEY,
            category TEXT NOT NULL
        );
        """

        executeSQL(createActivityTable)
        executeSQL(createSessionsTable)
        executeSQL(createDailySummariesTable)
        executeSQL(createCategoriesTable)

        // Create indexes for faster queries
        executeSQL("CREATE INDEX IF NOT EXISTS idx_activity_timestamp ON activity(timestamp);")
        executeSQL("CREATE INDEX IF NOT EXISTS idx_activity_session ON activity(session_id);")
        executeSQL("CREATE INDEX IF NOT EXISTS idx_sessions_start ON sessions(start_time);")
    }

    private func executeSQL(_ sql: String) {
        var statement: OpaquePointer?

        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
            let result = sqlite3_step(statement)
            if result != SQLITE_DONE && result != SQLITE_ROW {
                print("Error executing SQL: \(String(cString: sqlite3_errmsg(db)))")
            }
        } else {
            print("Error preparing SQL: \(String(cString: sqlite3_errmsg(db)))")
        }

        sqlite3_finalize(statement)
    }

    // MARK: - Activity Operations

    func saveActivity(_ activity: Activity) {
        queue.async { [weak self] in
            self?._saveActivity(activity)
        }
    }

    private func _saveActivity(_ activity: Activity) {
        let sql = "INSERT INTO activity (id, timestamp, app_name, window_title, duration_seconds, category, session_id) VALUES (?, ?, ?, ?, ?, ?, ?);"

        var statement: OpaquePointer?

        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
            let dateFormatter = ISO8601DateFormatter()
            let idStr = activity.id.uuidString
            let timestampStr = dateFormatter.string(from: activity.timestamp)
            let sessionIdStr = activity.sessionId?.uuidString

            sqlite3_bind_text(statement, 1, idStr, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 2, timestampStr, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 3, activity.appName, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 4, activity.windowTitle, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(statement, 5, Int32(activity.durationSeconds))
            sqlite3_bind_text(statement, 6, activity.category.rawValue, -1, SQLITE_TRANSIENT)
            if let sid = sessionIdStr {
                sqlite3_bind_text(statement, 7, sid, -1, SQLITE_TRANSIENT)
            } else {
                sqlite3_bind_null(statement, 7)
            }

            if sqlite3_step(statement) != SQLITE_DONE {
                print("Error saving activity: \(String(cString: sqlite3_errmsg(db)))")
            }
        }

        sqlite3_finalize(statement)
    }

    func getActivitiesForDate(_ date: Date) -> [Activity] {
        queue.sync { _getActivitiesForDate(date) }
    }

    private func _getActivitiesForDate(_ date: Date) -> [Activity] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let dateFormatter = ISO8601DateFormatter()
        let startStr = dateFormatter.string(from: startOfDay)
        let endStr = dateFormatter.string(from: endOfDay)

        let sql = """
        SELECT id, timestamp, app_name, window_title, duration_seconds, category, session_id
        FROM activity
        WHERE timestamp >= ? AND timestamp < ?
        ORDER BY timestamp DESC;
        """

        var activities: [Activity] = []
        var statement: OpaquePointer?

        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, startStr, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 2, endStr, -1, SQLITE_TRANSIENT)

            while sqlite3_step(statement) == SQLITE_ROW {
                if let activity = parseActivityRow(statement) {
                    activities.append(activity)
                }
            }
        }

        sqlite3_finalize(statement)
        return activities
    }

    private func parseActivityRow(_ statement: OpaquePointer?) -> Activity? {
        guard let statement = statement else { return nil }

        let dateFormatter = ISO8601DateFormatter()

        guard
            let idStr = sqlite3_column_text(statement, 0),
            let timestampStr = sqlite3_column_text(statement, 1),
            let appNameStr = sqlite3_column_text(statement, 2)
        else { return nil }

        let id = UUID(uuidString: String(cString: idStr)) ?? UUID()
        let timestamp = dateFormatter.date(from: String(cString: timestampStr)) ?? Date()
        let appName = String(cString: appNameStr)
        let windowTitle = sqlite3_column_text(statement, 3).map { String(cString: $0) } ?? ""
        let durationSeconds = Int(sqlite3_column_int(statement, 4))
        let categoryStr = sqlite3_column_text(statement, 5).map { String(cString: $0) } ?? "Uncategorized"
        let category = AppCategory(rawValue: categoryStr) ?? .uncategorized
        let sessionIdStr = sqlite3_column_text(statement, 6).map { String(cString: $0) }
        let sessionId = sessionIdStr.flatMap { UUID(uuidString: $0) }

        return Activity(
            id: id,
            timestamp: timestamp,
            appName: appName,
            windowTitle: windowTitle,
            durationSeconds: durationSeconds,
            category: category,
            sessionId: sessionId
        )
    }

    // MARK: - Session Operations

    func saveSession(_ session: FocusSession) {
        queue.async { [weak self] in
            self?._saveSession(session)
        }
    }

    private func _saveSession(_ session: FocusSession) {
        let sql = "INSERT OR REPLACE INTO sessions (id, task_name, start_time, end_time, allowed_apps, duration, status) VALUES (?, ?, ?, ?, ?, ?, ?);"

        var statement: OpaquePointer?

        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
            let dateFormatter = ISO8601DateFormatter()
            let encoder = JSONEncoder()
            let allowedAppsJson = try? encoder.encode(session.allowedApps)
            let allowedAppsStr = allowedAppsJson.flatMap { String(data: $0, encoding: .utf8) }
            let idStr = session.id.uuidString
            let startStr = dateFormatter.string(from: session.startTime)
            let endStr = session.endTime.map { dateFormatter.string(from: $0) }

            sqlite3_bind_text(statement, 1, idStr, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 2, session.taskName, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 3, startStr, -1, SQLITE_TRANSIENT)
            if let end = endStr {
                sqlite3_bind_text(statement, 4, end, -1, SQLITE_TRANSIENT)
            } else {
                sqlite3_bind_null(statement, 4)
            }
            if let apps = allowedAppsStr {
                sqlite3_bind_text(statement, 5, apps, -1, SQLITE_TRANSIENT)
            } else {
                sqlite3_bind_null(statement, 5)
            }
            sqlite3_bind_int(statement, 6, Int32(session.duration ?? 0))
            sqlite3_bind_text(statement, 7, session.status.rawValue, -1, SQLITE_TRANSIENT)

            if sqlite3_step(statement) != SQLITE_DONE {
                print("Error saving session: \(String(cString: sqlite3_errmsg(db)))")
            }
        }

        sqlite3_finalize(statement)
    }

    // MARK: - Statistics

    func getTotalFocusTimeForDate(_ date: Date) -> TimeInterval {
        queue.sync { _getTotalFocusTimeForDate(date) }
    }

    private func _getTotalFocusTimeForDate(_ date: Date) -> TimeInterval {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let dateFormatter = ISO8601DateFormatter()
        let startStr = dateFormatter.string(from: startOfDay)
        let endStr = dateFormatter.string(from: endOfDay)

        let sql = """
        SELECT SUM(duration_seconds) FROM activity
        WHERE session_id IS NOT NULL
        AND timestamp >= ? AND timestamp < ?;
        """

        var statement: OpaquePointer?
        var totalSeconds: Int = 0

        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, startStr, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 2, endStr, -1, SQLITE_TRANSIENT)

            if sqlite3_step(statement) == SQLITE_ROW {
                totalSeconds = Int(sqlite3_column_int(statement, 0))
            }
        }

        sqlite3_finalize(statement)
        return TimeInterval(totalSeconds)
    }

    /// Export all activity data as CSV string
    func exportActivityCSV() -> String {
        queue.sync { _exportActivityCSV() }
    }

    private func _exportActivityCSV() -> String {
        var csv = "timestamp,app_name,window_title,duration_seconds,category,session_id\n"
        let sql = "SELECT timestamp, app_name, window_title, duration_seconds, category, session_id FROM activity ORDER BY timestamp;"

        var statement: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
            while sqlite3_step(statement) == SQLITE_ROW {
                let timestamp = sqlite3_column_text(statement, 0).map { String(cString: $0) } ?? ""
                let appName = sqlite3_column_text(statement, 1).map { String(cString: $0) } ?? ""
                let windowTitle = sqlite3_column_text(statement, 2).map { String(cString: $0) } ?? ""
                let duration = Int(sqlite3_column_int(statement, 3))
                let category = sqlite3_column_text(statement, 4).map { String(cString: $0) } ?? ""
                let sessionId = sqlite3_column_text(statement, 5).map { String(cString: $0) } ?? ""

                // Escape CSV fields that might contain commas/quotes
                let escapedTitle = windowTitle.contains(",") || windowTitle.contains("\"")
                    ? "\"\(windowTitle.replacingOccurrences(of: "\"", with: "\"\""))\""
                    : windowTitle

                csv += "\(timestamp),\(appName),\(escapedTitle),\(duration),\(category),\(sessionId)\n"
            }
        }
        sqlite3_finalize(statement)
        return csv
    }

    /// Delete all data from all tables
    func clearAllData() {
        queue.sync {
            executeSQL("DELETE FROM activity;")
            executeSQL("DELETE FROM sessions;")
            executeSQL("DELETE FROM daily_summaries;")
            executeSQL("DELETE FROM app_categories;")
            executeSQL("VACUUM;")
        }
    }

    func getAppUsageForDate(_ date: Date) -> [(appName: String, seconds: Int)] {
        queue.sync { _getAppUsageForDate(date) }
    }

    private func _getAppUsageForDate(_ date: Date) -> [(appName: String, seconds: Int)] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let dateFormatter = ISO8601DateFormatter()
        let startStr = dateFormatter.string(from: startOfDay)
        let endStr = dateFormatter.string(from: endOfDay)

        let sql = """
        SELECT app_name, SUM(duration_seconds) as total
        FROM activity
        WHERE timestamp >= ? AND timestamp < ?
        GROUP BY app_name
        ORDER BY total DESC;
        """

        var results: [(String, Int)] = []
        var statement: OpaquePointer?

        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, startStr, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(statement, 2, endStr, -1, SQLITE_TRANSIENT)

            while sqlite3_step(statement) == SQLITE_ROW {
                if let appNameStr = sqlite3_column_text(statement, 0) {
                    let appName = String(cString: appNameStr)
                    let seconds = Int(sqlite3_column_int(statement, 1))
                    results.append((appName, seconds))
                }
            }
        }

        sqlite3_finalize(statement)
        return results
    }
}
