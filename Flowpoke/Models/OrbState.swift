import SwiftUI

/// Represents the 5 visual states of the orb mascot
enum OrbState: String, CaseIterable, Equatable {
    case resting      // idle, no focus session
    case lightFocus   // focusing, not distracted
    case deepFlow     // focusing >15min without distraction
    case disturbed    // distracted during focus
    case brokenFlow   // sustained distraction, high alert level

    // MARK: - Visual Properties

    /// Primary glow color for this state
    var glowColor: Color {
        switch self {
        case .resting:    return Color(red: 1.0, green: 0.96, blue: 0.90)   // warm cream #FFF5E6
        case .lightFocus: return Color(red: 0.55, green: 0.36, blue: 0.96)  // purple #8B5CF6
        case .deepFlow:   return Color(red: 0.23, green: 0.51, blue: 0.96)  // blue #3B82F6
        case .disturbed:  return Color(red: 0.98, green: 0.45, blue: 0.09)  // orange #F97316
        case .brokenFlow: return Color(red: 0.94, green: 0.27, blue: 0.27)  // red #EF4444
        }
    }

    /// Secondary color for gradient edges
    var secondaryColor: Color {
        switch self {
        case .resting:    return Color(red: 0.99, green: 0.91, blue: 0.54)  // soft gold #FDE68A
        case .lightFocus: return Color(red: 0.65, green: 0.55, blue: 0.98)  // light purple #A78BFA
        case .deepFlow:   return Color(red: 0.38, green: 0.65, blue: 0.98)  // light blue #60A5FA
        case .disturbed:  return Color(red: 0.99, green: 0.73, blue: 0.45)  // light orange #FDBA74
        case .brokenFlow: return Color(red: 0.99, green: 0.65, blue: 0.65)  // light red #FCA5A5
        }
    }

    /// Number of sparkle particles to show
    var sparkleCount: Int {
        switch self {
        case .resting:    return 0
        case .lightFocus: return 5
        case .deepFlow:   return 10
        case .disturbed:  return 5
        case .brokenFlow: return 6
        }
    }

    /// Whether sparkles should flicker erratically
    var sparklesErratic: Bool {
        switch self {
        case .disturbed, .brokenFlow: return true
        default: return false
        }
    }

    /// Whether the orb should show crack lines
    var showCracks: Bool {
        switch self {
        case .disturbed, .brokenFlow: return true
        default: return false
        }
    }

    /// Crack severity (0 = none, 0.5 = subtle, 1.0 = prominent)
    var crackSeverity: Double {
        switch self {
        case .disturbed:  return 0.5
        case .brokenFlow: return 1.0
        default:          return 0.0
        }
    }

    /// Name of the creature PNG asset (without extension)
    var creatureAssetName: String {
        switch self {
        case .resting:    return "poke-resting"
        case .lightFocus: return "poke-lightfocus"
        case .deepFlow:   return "poke-deepflow"
        case .disturbed:  return "poke-disturbed"
        case .brokenFlow: return "poke-brokenflow"
        }
    }

    /// Scale factor — 1.25x baseline, grows angry when distracted
    var orbScale: CGFloat {
        switch self {
        case .resting:    return 1.25
        case .lightFocus: return 1.25
        case .deepFlow:   return 1.25
        case .disturbed:  return 1.65
        case .brokenFlow: return 1.95
        }
    }

    /// Outer shadow/glow radius
    var glowRadius: CGFloat {
        switch self {
        case .resting:    return 6
        case .lightFocus: return 14
        case .deepFlow:   return 20
        case .disturbed:  return 12
        case .brokenFlow: return 16
        }
    }

    /// Glow intensity (opacity)
    var glowIntensity: Double {
        switch self {
        case .resting:    return 0.3
        case .lightFocus: return 0.7
        case .deepFlow:   return 0.85
        case .disturbed:  return 0.7
        case .brokenFlow: return 0.8
        }
    }

    // MARK: - Expression

    /// Target facial expression and body posture for this state
    var expression: PokeExpression {
        switch self {
        case .resting:    return .resting
        case .lightFocus: return .lightFocus
        case .deepFlow:   return .deepFlow
        case .disturbed:  return .disturbed
        case .brokenFlow: return .brokenFlow
        }
    }

    // MARK: - State Derivation

    /// Derive the current orb state from app state values
    static func derive(
        focusState: FocusState,
        isDistracted: Bool,
        currentAlertLevel: Int,
        undisturbedFocusDuration: TimeInterval
    ) -> OrbState {
        // No active focus session
        guard focusState == .focusing else {
            return .resting
        }

        // Distracted during focus
        if isDistracted {
            if currentAlertLevel >= 2 {
                return .brokenFlow
            }
            return .disturbed
        }

        // Sustained uninterrupted focus (15 minutes)
        if undisturbedFocusDuration >= 15 * 60 {
            return .deepFlow
        }

        return .lightFocus
    }

    // MARK: - Transition Duration

    /// How long the color transition should take when moving to this state
    func transitionDuration(from previous: OrbState) -> Double {
        switch (previous, self) {
        case (_, .disturbed), (_, .brokenFlow):
            return 0.4  // Quick for alerts
        case (.disturbed, .lightFocus), (.brokenFlow, .lightFocus):
            return 0.8  // Relief
        case (.lightFocus, .deepFlow):
            return 2.0  // Gradual zen
        default:
            return 1.0  // Standard
        }
    }
}
