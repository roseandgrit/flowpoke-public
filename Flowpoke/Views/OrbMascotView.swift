import SwiftUI
import Combine

/// Orb-based mascot that reflects focus state through glow, sparkles, and creature expression
struct OrbMascotView: View {
    @EnvironmentObject var appState: AppState

    let size: CGFloat

    // MARK: - Animation State

    @State private var animatedOrbState: OrbState = .resting
    @State private var glowColor: Color = OrbState.resting.glowColor
    @State private var secondaryColor: Color = OrbState.resting.secondaryColor
    @State private var glowRadius: CGFloat = OrbState.resting.glowRadius
    @State private var glowIntensity: Double = OrbState.resting.glowIntensity
    @State private var sparkleCount: Int = 0
    @State private var showCracks: Bool = false
    @State private var crackSeverity: Double = 0.0
    @State private var orbScale: CGFloat = 1.0

    // Expression state (animated between orb states)
    @State private var eyeOpenness: CGFloat = PokeExpression.resting.eyeOpenness
    @State private var eyeWidthScale: CGFloat = PokeExpression.resting.eyeWidthScale
    @State private var mouthCurve: CGFloat = PokeExpression.resting.mouthCurve
    @State private var mouthOpenness: CGFloat = PokeExpression.resting.mouthOpenness
    @State private var cheekBlush: CGFloat = PokeExpression.resting.cheekBlush
    @State private var bodyTension: CGFloat = PokeExpression.resting.bodyTension

    // Reminder bounce
    @State private var bounceOffset: CGFloat = 0
    @State private var bounceScale: CGFloat = 1.0
    @State private var showReminderSparkles = false

    init(size: CGFloat = 64) {
        self.size = size
    }

    // MARK: - Derived State

    private var derivedState: OrbState {
        OrbState.derive(
            focusState: appState.focusState,
            isDistracted: appState.isDistracted,
            currentAlertLevel: appState.currentAlertLevel,
            undisturbedFocusDuration: appState.undisturbedFocusDuration
        )
    }

    /// The orb takes up ~78% of the frame, leaving room for glow
    private var orbDiameter: CGFloat { size * 0.78 }

    // MARK: - Body

    var body: some View {
        ZStack {
            // Layer 1: Outer glow (via shadows)
            outerGlow

            // Layer 2: Glass orb body
            glassOrbBody

            // Layer 3: Rim highlight stroke
            rimHighlight

            // Layer 4: Inner glow
            innerGlow

            // Layer 5: Creature
            creatureLayer

            // Layer 6: Glass reflection (top highlight)
            glassReflection

            // Layer 7: Sparkle particles (above creature so they're visible)
            if sparkleCount > 0 {
                OrbSparkleView(
                    count: sparkleCount,
                    color: glowColor,
                    orbSize: orbDiameter,
                    erratic: animatedOrbState.sparklesErratic
                )
            }

            // Layer 8: Crack overlay
            if showCracks {
                CrackOverlayView(
                    size: orbDiameter,
                    severity: crackSeverity,
                    color: glowColor
                )
                .transition(.opacity)
            }

            // Layer 9: Reminder sparkles (orange bells)
            if showReminderSparkles {
                reminderSparkles
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(orbScale)
        .offset(y: bounceOffset)
        .scaleEffect(bounceScale)
        .onAppear {
            transitionTo(derivedState)
        }
        .onChange(of: appState.focusState) { _, _ in
            checkStateChange()
        }
        .onChange(of: appState.isDistracted) { _, _ in
            checkStateChange()
        }
        .onChange(of: appState.currentAlertLevel) { _, _ in
            checkStateChange()
        }
        // Poll for deep flow threshold crossing (every 5 seconds)
        .onReceive(Timer.publish(every: 5, on: .main, in: .common).autoconnect()) { _ in
            checkStateChange()
        }
        .onReceive(NotificationCenter.default.publisher(for: .reminderFired)) { _ in
            triggerReminderBounce()
        }
    }

    // MARK: - Orb Layers

    @ViewBuilder
    private var creatureLayer: some View {
        let creatureSize = orbDiameter * 0.80
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let anim = CreatureAnimation.forState(animatedOrbState, time: time)

            ZStack {
                // Faceless body PNG
                Image(nsImage: facelessImage)
                    .resizable()
                    .scaledToFit()

                // Animated face overlay
                PokeFaceView(
                    size: creatureSize,
                    eyeOpenness: eyeOpenness,
                    eyeWidthScale: eyeWidthScale,
                    mouthCurve: mouthCurve,
                    mouthOpenness: mouthOpenness,
                    cheekBlush: cheekBlush,
                    allowIdleBehaviors: animatedOrbState == .resting,
                    agitated: animatedOrbState == .disturbed || animatedOrbState == .brokenFlow
                )
                .offset(y: -creatureSize * 0.05)
            }
            .frame(width: creatureSize, height: creatureSize)
            .offset(x: anim.offsetX, y: anim.offsetY)
            .scaleEffect(anim.scale)
            .rotationEffect(.degrees(anim.rotation))
        }
    }

    private var facelessImage: NSImage {
        NSImage(named: "poke-faceless") ?? NSImage()
    }

    private var outerGlow: some View {
        Circle()
            .fill(glowColor.opacity(0.08))
            .frame(width: orbDiameter, height: orbDiameter)
            .shadow(color: glowColor.opacity(glowIntensity), radius: glowRadius)
            .shadow(color: glowColor.opacity(glowIntensity * 0.6), radius: glowRadius * 1.5)
    }

    private var glassOrbBody: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        glowColor.opacity(0.55),
                        glowColor.opacity(0.25),
                        glowColor.opacity(0.10)
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: orbDiameter / 2
                )
            )
            .frame(width: orbDiameter, height: orbDiameter)
    }

    private var rimHighlight: some View {
        Circle()
            .stroke(
                AngularGradient(
                    colors: [
                        Color.white.opacity(0.5),
                        secondaryColor.opacity(0.3),
                        Color.white.opacity(0.1),
                        glowColor.opacity(0.2),
                        Color.white.opacity(0.5)
                    ],
                    center: .center
                ),
                lineWidth: max(1.0, orbDiameter / 40)
            )
            .frame(width: orbDiameter, height: orbDiameter)
    }

    private var innerGlow: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        glowColor.opacity(0.45),
                        glowColor.opacity(0.15),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: orbDiameter * 0.3
                )
            )
            .frame(width: orbDiameter * 0.6, height: orbDiameter * 0.6)
    }

    private var glassReflection: some View {
        Ellipse()
            .fill(Color.white.opacity(0.18))
            .frame(width: orbDiameter * 0.45, height: orbDiameter * 0.18)
            .offset(y: -orbDiameter * 0.25)
            .blur(radius: max(1, orbDiameter / 50))
    }

    // MARK: - Reminder Sparkles

    private var reminderSparkles: some View {
        ForEach(0..<5, id: \.self) { i in
            Image(systemName: "bell.fill")
                .font(.system(size: max(5, orbDiameter * 0.12)))
                .foregroundColor(.orange)
                .offset(
                    x: CGFloat.random(in: -orbDiameter/2...orbDiameter/2),
                    y: CGFloat.random(in: -orbDiameter/2...orbDiameter/2)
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

    // MARK: - State Transitions

    private func checkStateChange() {
        let newState = derivedState
        if newState != animatedOrbState {
            transitionTo(newState)
        }
    }

    private func transitionTo(_ newState: OrbState) {
        let duration = newState.transitionDuration(from: animatedOrbState)

        // Animate color morphing
        withAnimation(.easeInOut(duration: duration)) {
            glowColor = newState.glowColor
            secondaryColor = newState.secondaryColor
            glowIntensity = newState.glowIntensity
        }

        // Animate glow radius + scale
        withAnimation(.easeInOut(duration: duration * 0.7)) {
            glowRadius = newState.glowRadius
        }

        // Animate orb scale — spring for angry growth, ease for calm shrink
        if newState.orbScale > orbScale {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                orbScale = newState.orbScale
            }
        } else {
            withAnimation(.easeInOut(duration: duration)) {
                orbScale = newState.orbScale
            }
        }

        // Sparkle count (sparkles fade naturally via Canvas)
        withAnimation(.easeInOut(duration: 0.5)) {
            sparkleCount = newState.sparkleCount
        }

        // Crack overlay
        withAnimation(.easeInOut(duration: 0.6)) {
            showCracks = newState.showCracks
            crackSeverity = newState.crackSeverity
        }

        // Animate creature expression (slightly faster than glow for responsiveness)
        let expr = newState.expression
        withAnimation(.easeInOut(duration: duration * 0.8)) {
            eyeOpenness = expr.eyeOpenness
            eyeWidthScale = expr.eyeWidthScale
            mouthCurve = expr.mouthCurve
            mouthOpenness = expr.mouthOpenness
            cheekBlush = expr.cheekBlush
            bodyTension = expr.bodyTension
        }

        animatedOrbState = newState
    }

    // MARK: - Reminder Bounce

    private func triggerReminderBounce() {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.4)) {
            bounceScale = 1.2
            bounceOffset = -12
        }

        showReminderSparkles = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                bounceScale = 1.0
                bounceOffset = 0
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            showReminderSparkles = false
        }
    }

    /// Celebration burst for goal achievement
    func celebrate() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
            bounceScale = 1.3
            bounceOffset = -20
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(.spring()) {
                bounceScale = 1.0
                bounceOffset = 0
            }
        }
    }
}

// MARK: - Creature Body Animations

private struct CreatureAnimation {
    let offsetX: CGFloat
    let offsetY: CGFloat
    let scale: CGFloat
    let rotation: Double

    static func forState(_ state: OrbState, time: TimeInterval) -> CreatureAnimation {
        switch state {
        case .resting:
            // Gentle breathing float — slow, peaceful
            return CreatureAnimation(
                offsetX: sin(time * 1.2) * 0.4,
                offsetY: sin(time * 0.8) * 1.8,
                scale: 1.0 + sin(time * 0.8) * 0.012,
                rotation: sin(time * 0.6) * 0.5
            )

        case .lightFocus:
            // Subtle bouncy energy — alive, engaged
            return CreatureAnimation(
                offsetX: sin(time * 1.8) * 0.6,
                offsetY: sin(time * 1.5) * 2.2,
                scale: 1.0 + sin(time * 1.5) * 0.018,
                rotation: sin(time * 1.0) * 0.8
            )

        case .deepFlow:
            // Slow zen hover — smooth, transcendent
            return CreatureAnimation(
                offsetX: sin(time * 0.7) * 0.3,
                offsetY: sin(time * 0.5) * 1.5,
                scale: 1.0 + sin(time * 0.5) * 0.008,
                rotation: sin(time * 0.4) * 0.3
            )

        case .disturbed:
            // Trembling shake — anxious, jittery
            return CreatureAnimation(
                offsetX: sin(time * 35) * 1.8,
                offsetY: sin(time * 28) * 0.8,
                scale: 1.0 + sin(time * 20) * 0.01,
                rotation: sin(time * 30) * 1.2
            )

        case .brokenFlow:
            // Droop + shiver — sad, defeated
            return CreatureAnimation(
                offsetX: sin(time * 40) * 1.2,
                offsetY: 2.5 + sin(time * 25) * 0.5,
                scale: 0.96 + sin(time * 18) * 0.008,
                rotation: sin(time * 35) * 0.8
            )
        }
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 30) {
        HStack(spacing: 20) {
            OrbMascotView(size: 84)
            OrbMascotView(size: 64)
            OrbMascotView(size: 48)
        }
    }
    .padding(40)
    .background(Color.black.opacity(0.9))
    .environmentObject(AppState.shared)
}
