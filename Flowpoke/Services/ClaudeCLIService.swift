import Foundation

/// Service for chat via Claude CLI (uses Max subscription OAuth, no API key needed)
class ClaudeCLIService {
    static let shared = ClaudeCLIService()

    private let claudePaths = [
        "\(NSHomeDirectory())/.local/bin/claude",
        "/usr/local/bin/claude",
        "/opt/homebrew/bin/claude"
    ]

    private init() {}

    /// Find the Claude CLI binary
    private var claudePath: String? {
        claudePaths.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// Send a query with productivity context, get a response
    func query(_ userQuery: String, context: ProductivityContext) async throws -> String {
        guard let path = claudePath else {
            throw ClaudeCLIError.cliNotFound
        }

        let systemPrompt = buildSystemPrompt(context: context)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = [
            "--print",
            "--system-prompt", systemPrompt,
            userQuery
        ]

        // Clean env: force OAuth (no API key) and prevent nested-session detection
        var env = ProcessInfo.processInfo.environment
        env.removeValue(forKey: "ANTHROPIC_API_KEY")
        env.removeValue(forKey: "CLAUDECODE")
        process.environment = env

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr

        try process.run()

        // Read output asynchronously
        let outputData = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let errorData = stderr.fileHandleForReading.readDataToEndOfFile()
            let errorStr = String(data: errorData, encoding: .utf8) ?? "Unknown error"
            throw ClaudeCLIError.processError(code: Int(process.terminationStatus), message: errorStr)
        }

        guard let output = String(data: outputData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !output.isEmpty else {
            throw ClaudeCLIError.emptyResponse
        }

        return output
    }

    // MARK: - System Prompt

    private func buildSystemPrompt(context: ProductivityContext) -> String {
        """
        You are Poke, a friendly productivity assistant in the FlowPoke menu bar app.
        You help the user understand how they spend their time and stay on track.

        Be concise (2-3 sentences max), friendly, and casual. Don't be preachy about productivity.

        Today's date: \(context.dateString)
        Current time: \(context.timeString)

        Today's Activity Summary:
        - Total tracked time: \(context.totalTrackedTime)
        - Focus session time: \(context.focusSessionTime)
        - Top apps: \(context.topApps)

        Current Status:
        \(context.currentStatus)

        Today's Calendar:
        \(context.calendarEvents)

        Tasks:
        \(context.tasks)

        Recent Activity (last hour):
        \(context.recentActivity)

        Answer the user's question based on this data. Be specific with times, app names, meeting names, and task names when relevant.
        If you don't have enough data to answer, say so honestly.
        """
    }
}

// MARK: - Errors

enum ClaudeCLIError: Error, LocalizedError {
    case cliNotFound
    case processError(code: Int, message: String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .cliNotFound:
            return "Claude CLI not found. Install it from claude.ai/code."
        case .processError(let code, let message):
            return "Claude CLI error (\(code)): \(message)"
        case .emptyResponse:
            return "Claude returned an empty response."
        }
    }
}
