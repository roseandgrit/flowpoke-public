import SwiftUI

/// DEPRECATED: Replaced by OrbMascotView (P5 orb system).
/// Kept as fallback reference. See OrbMascotView.swift for the active mascot.
struct MascotView: View {
    @EnvironmentObject var appState: AppState

    let size: CGFloat

    @State private var bobOffset: CGFloat = 0
    @State private var wobbleAngle: Double = 0
    @State private var pulseScale: CGFloat = 1.0
    @State private var isAnimating = false
    @State private var showReminderSparkles = false

    init(size: CGFloat = 50) {
        self.size = size
    }

    var body: some View {
        ZStack {
            // The blob
            mascotImage
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .offset(y: bobOffset)
                .rotationEffect(.degrees(wobbleAngle))
                .scaleEffect(pulseScale)

            // Sparkles for focus state
            if appState.focusState == .focusing && !appState.isDistracted {
                sparkles
            }

            // Reminder sparkles (gold/warm)
            if showReminderSparkles {
                reminderSparkles
            }
        }
        .onAppear {
            startIdleAnimation()
        }
        .onChange(of: appState.isDistracted) { _, isDistracted in
            if isDistracted {
                startWorriedAnimation()
            } else {
                startIdleAnimation()
            }
        }
        .onChange(of: appState.focusState) { _, newState in
            if newState == .focusing {
                startHappyAnimation()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .reminderFired)) { _ in
            triggerReminderBounce()
        }
    }

    // MARK: - Mascot Image

    private var mascotImage: Image {
        // Try loading from bundle Resources
        if let url = Bundle.main.url(forResource: "Mascot", withExtension: "png"),
           let nsImage = NSImage(contentsOf: url) {
            return Image(nsImage: nsImage)
        }
        // Try from Resources subdirectory
        if let url = Bundle.main.url(forResource: "Mascot", withExtension: "png", subdirectory: "Resources"),
           let nsImage = NSImage(contentsOf: url) {
            return Image(nsImage: nsImage)
        }
        // Try named image (asset catalog)
        if let nsImage = NSImage(named: "Mascot") {
            return Image(nsImage: nsImage)
        }
        // Fallback to purple heart
        return Image(systemName: "heart.fill")
    }

    // MARK: - Sparkles

    private var sparkles: some View {
        ForEach(0..<3, id: \.self) { i in
            Image(systemName: "sparkle")
                .font(.system(size: 8))
                .foregroundColor(.yellow)
                .offset(
                    x: CGFloat.random(in: -size/2...size/2),
                    y: CGFloat.random(in: -size/2...size/2)
                )
                .opacity(isAnimating ? 1 : 0)
                .animation(
                    .easeInOut(duration: 0.8)
                    .repeatForever(autoreverses: true)
                    .delay(Double(i) * 0.3),
                    value: isAnimating
                )
        }
    }

    // MARK: - Reminder Sparkles

    private var reminderSparkles: some View {
        ForEach(0..<5, id: \.self) { i in
            Image(systemName: "bell.fill")
                .font(.system(size: 6))
                .foregroundColor(.orange)
                .offset(
                    x: CGFloat.random(in: -size/2...size/2),
                    y: CGFloat.random(in: -size/2...size/2)
                )
                .opacity(showReminderSparkles ? 1 : 0)
                .scaleEffect(showReminderSparkles ? 1.2 : 0.5)
                .animation(
                    .easeInOut(duration: 0.6)
                    .repeatCount(3, autoreverses: true)
                    .delay(Double(i) * 0.15),
                    value: showReminderSparkles
                )
        }
    }

    // MARK: - Animations

    /// Bounce + sparkle when a reminder fires
    private func triggerReminderBounce() {
        // Bounce up
        withAnimation(.spring(response: 0.25, dampingFraction: 0.4)) {
            pulseScale = 1.25
            bobOffset = -15
        }

        // Show sparkles
        showReminderSparkles = true

        // Return to normal after bounce
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                pulseScale = 1.0
                bobOffset = 0
            }
        }

        // Hide sparkles after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            showReminderSparkles = false
        }
    }

    private func startIdleAnimation() {
        isAnimating = true

        // No continuous animation - prevents fuzziness
        // Just reset to neutral position
        withAnimation(.spring(response: 0.3)) {
            bobOffset = 0
            wobbleAngle = 0
            pulseScale = 1.0
        }
    }

    private func startHappyAnimation() {
        isAnimating = true

        // More energetic bobbing
        withAnimation(
            .easeInOut(duration: 1.2)
            .repeatForever(autoreverses: true)
        ) {
            bobOffset = -8
        }

        // Happy wobble
        withAnimation(
            .easeInOut(duration: 1.5)
            .repeatForever(autoreverses: true)
        ) {
            wobbleAngle = 5
        }

        // Slight pulse
        withAnimation(
            .easeInOut(duration: 1.0)
            .repeatForever(autoreverses: true)
        ) {
            pulseScale = 1.05
        }
    }

    private func startWorriedAnimation() {
        isAnimating = false

        // Quick shake
        withAnimation(
            .easeInOut(duration: 0.15)
            .repeatForever(autoreverses: true)
        ) {
            wobbleAngle = -8
        }

        // Stop bobbing, look down
        withAnimation(.spring()) {
            bobOffset = 2
            pulseScale = 0.95
        }
    }

    /// Celebration burst - call this when goal is achieved
    func celebrate() {
        // Big bounce
        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
            pulseScale = 1.3
            bobOffset = -20
        }

        // Return to happy state
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(.spring()) {
                pulseScale = 1.1
                bobOffset = -8
            }
        }
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        MascotView(size: 80)
        MascotView(size: 50)
        MascotView(size: 30)
    }
    .padding()
    .background(Color.purple.opacity(0.2))
    .environmentObject(AppState.shared)
}
