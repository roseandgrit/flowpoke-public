import SwiftUI

/// Dashboard showing today's app usage and goal progress
struct DashboardView: View {
    @StateObject private var themeManager = ThemeManager.shared
    @AppStorage("dailyGoalMinutes") private var dailyGoalMinutes: Int = 240  // 4 hours default

    @State private var appUsage: [(appName: String, seconds: Int)] = []
    @State private var totalSeconds: Int = 0

    var theme: Theme { themeManager.current }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            // Goal progress section (left side)
            goalProgressSection
                .frame(width: 180)

            Divider()
                .background(theme.textSecondary.opacity(0.3))

            // Today's apps section (right side)
            todayAppsSection
                .frame(minWidth: 200)
        }
        .padding(16)
        .frame(width: 480, height: 280)
        .background(backgroundView)
        .clipShape(RoundedRectangle(cornerRadius: theme.cornerRadius))
        .shadow(color: .black.opacity(0.2), radius: theme.shadowRadius)
        .onAppear {
            loadAppUsage()
        }
    }

    // MARK: - Goal Progress

    private var goalProgressSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Today's Focus")
                    .font(.headline)
                    .foregroundColor(theme.text)

                Spacer()

                Text(formatDuration(totalSeconds))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundColor(theme.textSecondary)
            }

            // Progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background track
                    RoundedRectangle(cornerRadius: 4)
                        .fill(theme.surface)
                        .frame(height: 8)

                    // Progress fill
                    RoundedRectangle(cornerRadius: 4)
                        .fill(progressGradient)
                        .frame(width: min(progressWidth(in: geometry.size.width), geometry.size.width), height: 8)
                }
            }
            .frame(height: 8)

            // Goal text
            HStack {
                Text(goalAchieved ? "Goal reached!" : "Goal: \(dailyGoalMinutes / 60)h")
                    .font(.caption)
                    .foregroundColor(goalAchieved ? theme.accent : theme.textSecondary)

                Spacer()

                Text("\(progressPercent)%")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundColor(theme.textSecondary)
            }
        }
    }

    private var progressPercent: Int {
        let goalSeconds = dailyGoalMinutes * 60
        guard goalSeconds > 0 else { return 0 }
        return min(100, (totalSeconds * 100) / goalSeconds)
    }

    private var goalAchieved: Bool {
        totalSeconds >= (dailyGoalMinutes * 60)
    }

    private func progressWidth(in totalWidth: CGFloat) -> CGFloat {
        CGFloat(progressPercent) / 100.0 * totalWidth
    }

    private var progressGradient: LinearGradient {
        let color = goalAchieved ? Color.green : theme.accent
        return LinearGradient(
            colors: [color, color.opacity(0.7)],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    // MARK: - Today's Apps

    private var todayAppsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Today's Apps")
                .font(.headline)
                .foregroundColor(theme.text)

            if appUsage.isEmpty {
                Text("No activity recorded yet")
                    .font(.caption)
                    .foregroundColor(theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(appUsage.prefix(10), id: \.appName) { app in
                            AppUsageRow(
                                appName: app.appName,
                                seconds: app.seconds,
                                maxSeconds: appUsage.first?.seconds ?? 1,
                                theme: theme
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Background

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

    private func loadAppUsage() {
        appUsage = DatabaseService.shared.getAppUsageForDate(Date())
        totalSeconds = appUsage.reduce(0) { $0 + $1.seconds }
    }

    private func formatDuration(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60

        if hours > 0 {
            return String(format: "%dh %dm", hours, minutes)
        } else {
            return String(format: "%dm", minutes)
        }
    }
}

// MARK: - App Usage Row

struct AppUsageRow: View {
    let appName: String
    let seconds: Int
    let maxSeconds: Int
    let theme: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(appName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(theme.text)
                    .lineLimit(1)

                Spacer()

                Text(formatTime(seconds))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundColor(theme.textSecondary)
            }

            // Time bar (simple Rectangle, no Swift Charts)
            GeometryReader { geometry in
                RoundedRectangle(cornerRadius: 2)
                    .fill(barColor)
                    .frame(width: barWidth(in: geometry.size.width), height: 4)
            }
            .frame(height: 4)
        }
    }

    private var barColor: Color {
        // Color based on app category (simplified)
        let lowerName = appName.lowercased()

        // Productive apps (green)
        let productive = ["xcode", "cursor", "warp", "terminal", "claude", "obsidian", "granola"]
        if productive.contains(where: { lowerName.contains($0) }) {
            return .green.opacity(0.7)
        }

        // Communication (blue)
        let communication = ["slack", "discord", "messages", "zoom", "teams"]
        if communication.contains(where: { lowerName.contains($0) }) {
            return .blue.opacity(0.7)
        }

        // Browser/neutral (purple)
        let browser = ["dia", "safari", "chrome", "firefox", "arc"]
        if browser.contains(where: { lowerName.contains($0) }) {
            return theme.accent.opacity(0.7)
        }

        // Social/distraction (orange)
        let social = ["twitter", "x", "instagram", "facebook", "tiktok", "youtube"]
        if social.contains(where: { lowerName.contains($0) }) {
            return .orange.opacity(0.7)
        }

        // Default
        return theme.textSecondary.opacity(0.5)
    }

    private func barWidth(in totalWidth: CGFloat) -> CGFloat {
        guard maxSeconds > 0 else { return 0 }
        let ratio = CGFloat(seconds) / CGFloat(maxSeconds)
        return max(4, ratio * totalWidth)  // Min 4px for visibility
    }

    private func formatTime(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60

        if hours > 0 {
            return String(format: "%d:%02d", hours, minutes)
        } else {
            return String(format: "%dm", minutes)
        }
    }
}

// MARK: - Preview

#Preview {
    DashboardView()
        .frame(width: 480, height: 280)
}
