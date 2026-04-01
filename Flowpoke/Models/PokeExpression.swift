import Foundation

/// Defines the facial expression and body posture parameters for the creature
struct PokeExpression: Equatable {
    /// Eye openness: 0 = closed, 0.5 = half-lidded, 1.0 = fully open
    var eyeOpenness: CGFloat
    /// Eye width scale: 0.8 = squinted, 1.0 = normal, 1.3 = wide
    var eyeWidthScale: CGFloat
    /// Mouth curve: -1.0 = frown, 0 = neutral, 1.0 = smile
    var mouthCurve: CGFloat
    /// Mouth openness: 0 = closed line/curve, 1.0 = open "o" shape
    var mouthOpenness: CGFloat
    /// Cheek blush opacity: 0 = none, 1.0 = full pink blush
    var cheekBlush: CGFloat
    /// Body tension: 0 = relaxed/spread, 0.5 = normal, 1.0 = contracted/tense
    var bodyTension: CGFloat

    // MARK: - State Expressions

    /// Calm idle — sleepy crescent eyes, gentle smile, warm blush
    static let resting = PokeExpression(
        eyeOpenness: 0.40, eyeWidthScale: 1.0,
        mouthCurve: 0.3, mouthOpenness: 0,
        cheekBlush: 0.4, bodyTension: 0.15
    )

    /// Actively focusing — alert dot eyes, small smile
    static let lightFocus = PokeExpression(
        eyeOpenness: 0.85, eyeWidthScale: 1.0,
        mouthCurve: 0.25, mouthOpenness: 0,
        cheekBlush: 0.15, bodyTension: 0.35
    )

    /// 15+ min sustained flow — nearly closed zen crescents, serene smile, warm blush
    static let deepFlow = PokeExpression(
        eyeOpenness: 0.08, eyeWidthScale: 1.0,
        mouthCurve: 0.5, mouthOpenness: 0,
        cheekBlush: 0.5, bodyTension: 0.25
    )

    /// Distracted during focus — wider worried dot eyes, frown, tense
    static let disturbed = PokeExpression(
        eyeOpenness: 0.80, eyeWidthScale: 1.1,
        mouthCurve: -0.3, mouthOpenness: 0,
        cheekBlush: 0, bodyTension: 0.7
    )

    /// Sustained distraction — big dot eyes, open frown, contracted
    static let brokenFlow = PokeExpression(
        eyeOpenness: 1.0, eyeWidthScale: 1.2,
        mouthCurve: -0.5, mouthOpenness: 0.3,
        cheekBlush: 0, bodyTension: 1.0
    )
}
