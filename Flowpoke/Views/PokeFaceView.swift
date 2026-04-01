import SwiftUI
import Combine

/// Kawaii face — simple crescents for sleepy eyes, dots for open eyes, tiny mouth, blush cheeks
struct PokeFaceView: View {
    let size: CGFloat

    // Expression parameters (animated externally via withAnimation)
    let eyeOpenness: CGFloat
    let eyeWidthScale: CGFloat
    let mouthCurve: CGFloat
    let mouthOpenness: CGFloat
    let cheekBlush: CGFloat

    /// When true, enables idle personality behaviors (peek, wink, slow blink) in addition to regular blinks
    var allowIdleBehaviors: Bool = false

    /// When true, blinks faster and more erratically (disturbed/approaching brokenFlow)
    var agitated: Bool = false

    // MARK: - Idle Behavior State

    private enum IdleBehavior {
        case none
        case blink          // both eyes close briefly
        case peek           // both eyes open — sleepy peek with tiny dots
        case wink           // one eye opens wider (still crescents), other stays
        case slowBlink      // eyes widen, hold, gentle close-and-reopen
    }

    @State private var activeBehavior: IdleBehavior = .none
    @State private var behaviorStartTime: Date = .distantPast
    @State private var nextEventCountdown: TimeInterval = 5.0
    @State private var winkIsLeft: Bool = false

    // MARK: - Timing

    // Blink (quick)
    private let blinkCloseTime: TimeInterval = 0.15
    private let blinkHoldTime: TimeInterval = 0.02
    private let blinkOpenTime: TimeInterval = 0.10
    private var blinkTotalTime: TimeInterval { blinkCloseTime + blinkHoldTime + blinkOpenTime }

    // Peek (slow, sleepy eye-open)
    private let peekOpenTime: TimeInterval = 0.5
    private let peekHoldTime: TimeInterval = 1.2
    private let peekCloseTime: TimeInterval = 0.6
    private var peekTotalTime: TimeInterval { peekOpenTime + peekHoldTime + peekCloseTime }

    // Wink (one eye widens in crescent range)
    private let winkOpenTime: TimeInterval = 0.35
    private let winkHoldTime: TimeInterval = 0.6
    private let winkCloseTime: TimeInterval = 0.4
    private var winkTotalTime: TimeInterval { winkOpenTime + winkHoldTime + winkCloseTime }

    // Slow blink (widen, hold, close, reopen)
    private let slowBlinkOpenTime: TimeInterval = 0.4
    private let slowBlinkHoldOpenTime: TimeInterval = 0.5
    private let slowBlinkCloseTime: TimeInterval = 0.25
    private let slowBlinkHoldClosedTime: TimeInterval = 0.1
    private let slowBlinkReopenTime: TimeInterval = 0.35
    private var slowBlinkTotalTime: TimeInterval {
        slowBlinkOpenTime + slowBlinkHoldOpenTime + slowBlinkCloseTime + slowBlinkHoldClosedTime + slowBlinkReopenTime
    }

    /// Threshold: below this = crescent arcs, above = filled dots
    private let crescentThreshold: CGFloat = 0.55

    // Target openness values for idle behaviors (resting base is 0.40)
    private let peekTarget: CGFloat = 0.62
    private let winkTarget: CGFloat = 0.50
    private let slowBlinkTarget: CGFloat = 0.50

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, canvasSize in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let s = canvasSize.width

                let (leftOpen, rightOpen) = computeEyeOpenness(base: eyeOpenness, at: timeline.date)
                let (mouthCurveMod, mouthOpenMod) = computeMouthModifiers(at: timeline.date)

                // Idle micro-expression: very subtle mouth drift
                let microMouth = sin(time * 0.5) * 0.03

                let faceCenter = CGPoint(x: s / 2, y: s * 0.50)

                drawCheeks(context: &context, center: faceCenter, size: s)
                drawEyes(context: &context, center: faceCenter, size: s,
                         leftOpenness: leftOpen, rightOpenness: rightOpen)
                drawMouth(context: &context, center: faceCenter, size: s,
                          curve: mouthCurve + microMouth + mouthCurveMod,
                          openness: mouthOpenness + mouthOpenMod)
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
        .onAppear {
            nextEventCountdown = Double.random(in: 4...8)
        }
        .onReceive(Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()) { _ in
            tickIdleBehavior()
        }
    }

    // MARK: - Idle Behavior Logic

    private func tickIdleBehavior() {
        if activeBehavior != .none {
            let elapsed = Date().timeIntervalSince(behaviorStartTime)
            let duration: TimeInterval
            switch activeBehavior {
            case .blink:     duration = blinkTotalTime
            case .peek:      duration = peekTotalTime
            case .wink:      duration = winkTotalTime
            case .slowBlink: duration = slowBlinkTotalTime
            case .none:      duration = 0
            }
            if elapsed >= duration {
                activeBehavior = .none
                nextEventCountdown = nextCooldown()
            }
        } else {
            nextEventCountdown -= 0.5
            if nextEventCountdown <= 0 {
                startNextBehavior()
            }
        }
    }

    private func nextCooldown() -> TimeInterval {
        if agitated {
            // Nervous rapid blinking — gets faster as stress builds
            return Double.random(in: 0.8...2.0)
        } else if allowIdleBehaviors {
            return Double.random(in: 4...10)
        } else {
            return Double.random(in: 3...8)
        }
    }

    private func startNextBehavior() {
        behaviorStartTime = Date()

        if agitated {
            // When agitated: mostly rapid blinks, occasional nervous wide-eye
            let roll = Double.random(in: 0..<1)
            if roll < 0.85 {
                activeBehavior = .blink
            } else {
                // Nervous peek — eyes dart open
                activeBehavior = .peek
            }
        } else if allowIdleBehaviors {
            let roll = Double.random(in: 0..<1)
            if roll < 0.40 {
                activeBehavior = .blink
            } else if roll < 0.60 {
                activeBehavior = .peek
            } else if roll < 0.80 {
                activeBehavior = .wink
                winkIsLeft = Bool.random()
            } else {
                activeBehavior = .slowBlink
            }
        } else {
            activeBehavior = .blink
        }
    }

    // MARK: - Eye Openness Computation

    private func computeEyeOpenness(base: CGFloat, at date: Date) -> (CGFloat, CGFloat) {
        guard activeBehavior != .none else { return (base, base) }
        let elapsed = date.timeIntervalSince(behaviorStartTime)

        switch activeBehavior {
        case .none:
            return (base, base)

        case .blink:
            let factor = blinkFactor(elapsed: elapsed)
            return (base * factor, base * factor)

        case .peek:
            let value = peekOpenness(base: base, elapsed: elapsed)
            return (value, value)

        case .wink:
            let value = winkOpenness(base: base, elapsed: elapsed)
            return winkIsLeft ? (value, base) : (base, value)

        case .slowBlink:
            let value = slowBlinkOpenness(base: base, elapsed: elapsed)
            return (value, value)
        }
    }

    // MARK: - Mouth Modifiers

    /// Returns (curveDelta, opennessDelta) to add to mouth params during idle behaviors
    private func computeMouthModifiers(at date: Date) -> (CGFloat, CGFloat) {
        guard activeBehavior != .none else { return (0, 0) }
        let elapsed = date.timeIntervalSince(behaviorStartTime)

        switch activeBehavior {
        case .peek:
            // Wider smile while peeking, tiny "oh" at the moment eyes open
            if elapsed < peekOpenTime {
                // Opening — slight surprise "oh"
                let t = smoothstep(CGFloat(elapsed / peekOpenTime))
                return (0, t * 0.08)
            } else if elapsed < peekOpenTime + peekHoldTime {
                // Holding — warm smile
                let holdT = CGFloat((elapsed - peekOpenTime) / peekHoldTime)
                let smileFade = smoothstep(min(1, holdT * 3))  // smile grows in first third
                return (smileFade * 0.2, 0)
            } else {
                // Closing — fade back
                let t = smoothstep(CGFloat((elapsed - peekOpenTime - peekHoldTime) / peekCloseTime))
                return ((1 - t) * 0.2, 0)
            }

        case .slowBlink:
            // Gentle smile during open phase
            let t1 = slowBlinkOpenTime
            let t2 = t1 + slowBlinkHoldOpenTime
            if elapsed > t1 && elapsed < t2 {
                return (0.12, 0)
            }
            return (0, 0)

        default:
            return (0, 0)
        }
    }

    // MARK: - Interpolation Helpers

    private func smoothstep(_ t: CGFloat) -> CGFloat {
        let c = min(1, max(0, t))
        return c * c * (3 - 2 * c)
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }

    // MARK: - Behavior Curves

    private func blinkFactor(elapsed: TimeInterval) -> CGFloat {
        if elapsed < blinkCloseTime {
            return CGFloat(1.0 - elapsed / blinkCloseTime)
        } else if elapsed < blinkCloseTime + blinkHoldTime {
            return 0.0
        } else if elapsed < blinkTotalTime {
            return CGFloat((elapsed - blinkCloseTime - blinkHoldTime) / blinkOpenTime)
        }
        return 1.0
    }

    private func peekOpenness(base: CGFloat, elapsed: TimeInterval) -> CGFloat {
        if elapsed < peekOpenTime {
            let t = smoothstep(CGFloat(elapsed / peekOpenTime))
            return lerp(base, peekTarget, t)
        } else if elapsed < peekOpenTime + peekHoldTime {
            let holdElapsed = elapsed - peekOpenTime
            let drift = sin(holdElapsed * 2.0) * 0.015
            return peekTarget + CGFloat(drift)
        } else if elapsed < peekTotalTime {
            let t = smoothstep(CGFloat((elapsed - peekOpenTime - peekHoldTime) / peekCloseTime))
            return lerp(peekTarget, base, t)
        }
        return base
    }

    private func winkOpenness(base: CGFloat, elapsed: TimeInterval) -> CGFloat {
        if elapsed < winkOpenTime {
            let t = smoothstep(CGFloat(elapsed / winkOpenTime))
            return lerp(base, winkTarget, t)
        } else if elapsed < winkOpenTime + winkHoldTime {
            return winkTarget
        } else if elapsed < winkTotalTime {
            let t = smoothstep(CGFloat((elapsed - winkOpenTime - winkHoldTime) / winkCloseTime))
            return lerp(winkTarget, base, t)
        }
        return base
    }

    private func slowBlinkOpenness(base: CGFloat, elapsed: TimeInterval) -> CGFloat {
        let t1 = slowBlinkOpenTime
        let t2 = t1 + slowBlinkHoldOpenTime
        let t3 = t2 + slowBlinkCloseTime
        let t4 = t3 + slowBlinkHoldClosedTime

        if elapsed < t1 {
            return lerp(base, slowBlinkTarget, smoothstep(CGFloat(elapsed / t1)))
        } else if elapsed < t2 {
            return slowBlinkTarget
        } else if elapsed < t3 {
            return lerp(slowBlinkTarget, 0, smoothstep(CGFloat((elapsed - t2) / slowBlinkCloseTime)))
        } else if elapsed < t4 {
            return 0
        } else if elapsed < slowBlinkTotalTime {
            return lerp(0, base, smoothstep(CGFloat((elapsed - t4) / slowBlinkReopenTime)))
        }
        return base
    }

    // MARK: - Drawing: Eyes

    private func drawEyes(
        context: inout GraphicsContext,
        center: CGPoint,
        size: CGFloat,
        leftOpenness: CGFloat,
        rightOpenness: CGFloat
    ) {
        let eyeColor = Color(white: 0.20)
        let scale = size / 52.0

        let eyeY = center.y - size * 0.04
        let eyeSpread = size * 0.10
        let leftEyeX = center.x - eyeSpread
        let rightEyeX = center.x + eyeSpread

        drawSingleEye(context: &context, eyeX: leftEyeX, eyeY: eyeY,
                       size: size, scale: scale, openness: leftOpenness, eyeColor: eyeColor)
        drawSingleEye(context: &context, eyeX: rightEyeX, eyeY: eyeY,
                       size: size, scale: scale, openness: rightOpenness, eyeColor: eyeColor)
    }

    private func drawSingleEye(
        context: inout GraphicsContext,
        eyeX: CGFloat,
        eyeY: CGFloat,
        size: CGFloat,
        scale: CGFloat,
        openness: CGFloat,
        eyeColor: Color
    ) {
        if openness < crescentThreshold {
            let t = openness / crescentThreshold
            let arcHalfW = (2.5 + t * 0.8) * scale * eyeWidthScale
            let arcDepth = arcHalfW * (0.15 + t * 0.55)
            let strokeW = max(0.7, (0.8 + t * 0.2) * scale)

            var arc = Path()
            arc.move(to: CGPoint(x: eyeX - arcHalfW, y: eyeY))
            arc.addQuadCurve(
                to: CGPoint(x: eyeX + arcHalfW, y: eyeY),
                control: CGPoint(x: eyeX, y: eyeY + arcDepth)
            )
            context.stroke(arc, with: .color(eyeColor),
                           style: StrokeStyle(lineWidth: strokeW, lineCap: .round))
        } else {
            let t = (openness - crescentThreshold) / (1.0 - crescentThreshold)
            let dotR = (1.0 + t * 1.0) * scale * eyeWidthScale

            let dot = CGRect(x: eyeX - dotR, y: eyeY - dotR, width: dotR * 2, height: dotR * 2)
            context.fill(Ellipse().path(in: dot), with: .color(Color(white: 0.15)))

            let catchR = dotR * 0.35
            let catchX = eyeX + dotR * 0.25
            let catchY = eyeY - dotR * 0.3
            let catchlight = CGRect(x: catchX - catchR, y: catchY - catchR,
                                     width: catchR * 2, height: catchR * 2)
            context.fill(Ellipse().path(in: catchlight), with: .color(.white.opacity(0.9)))
        }
    }

    // MARK: - Drawing: Mouth

    private func drawMouth(
        context: inout GraphicsContext,
        center: CGPoint,
        size: CGFloat,
        curve: CGFloat,
        openness: CGFloat
    ) {
        let mouthColor = Color(white: 0.25)
        let scale = size / 52.0

        let mouthY = center.y + size * 0.07
        let mouthHalfW = size * 0.045
        let curveDepth = mouthHalfW * 1.2 * curve

        let leftX = center.x - mouthHalfW
        let rightX = center.x + mouthHalfW
        let controlY = mouthY + curveDepth

        if openness > 0.05 {
            let openH = mouthHalfW * 0.8 * openness
            var path = Path()
            path.move(to: CGPoint(x: leftX, y: mouthY))
            path.addQuadCurve(to: CGPoint(x: rightX, y: mouthY),
                              control: CGPoint(x: center.x, y: mouthY - curveDepth * 0.2))
            path.addQuadCurve(to: CGPoint(x: leftX, y: mouthY),
                              control: CGPoint(x: center.x, y: mouthY + openH + abs(curveDepth) * 0.3))
            path.closeSubpath()
            context.fill(path, with: .color(mouthColor.opacity(0.7)))
        } else {
            var path = Path()
            path.move(to: CGPoint(x: leftX, y: mouthY))
            path.addQuadCurve(to: CGPoint(x: rightX, y: mouthY),
                              control: CGPoint(x: center.x, y: controlY))
            let strokeW = max(0.6, 0.8 * scale)
            context.stroke(path, with: .color(mouthColor),
                           style: StrokeStyle(lineWidth: strokeW, lineCap: .round))
        }
    }

    // MARK: - Drawing: Cheeks

    private func drawCheeks(context: inout GraphicsContext, center: CGPoint, size: CGFloat) {
        guard cheekBlush > 0.01 else { return }

        let scale = size / 52.0
        let cheekW = 3.8 * scale
        let cheekH = 2.8 * scale
        let cheekY = center.y + size * 0.04
        let cheekSpread = size * 0.16

        let leftCheek = CGRect(x: center.x - cheekSpread - cheekW, y: cheekY - cheekH,
                                width: cheekW * 2, height: cheekH * 2)
        let rightCheek = CGRect(x: center.x + cheekSpread - cheekW, y: cheekY - cheekH,
                                 width: cheekW * 2, height: cheekH * 2)

        let blushColor = Color(red: 1.0, green: 0.72, blue: 0.75).opacity(Double(cheekBlush) * 0.35)
        context.fill(Ellipse().path(in: leftCheek), with: .color(blushColor))
        context.fill(Ellipse().path(in: rightCheek), with: .color(blushColor))
    }
}

// MARK: - Preview

#Preview("Poke Face Expressions") {
    VStack(spacing: 24) {
        HStack(spacing: 20) {
            VStack {
                facePreview(.resting, size: 52, idle: true)
                Text("Resting (idle)").font(.caption2)
            }
            VStack {
                facePreview(.lightFocus, size: 52)
                Text("Focus").font(.caption2)
            }
            VStack {
                facePreview(.deepFlow, size: 52)
                Text("Deep Flow").font(.caption2)
            }
            VStack {
                facePreview(.disturbed, size: 52, agitated: true)
                Text("Disturbed").font(.caption2)
            }
            VStack {
                facePreview(.brokenFlow, size: 52, agitated: true)
                Text("Broken").font(.caption2)
            }
        }
    }
    .padding(40)
    .background(Color(white: 0.95))
}

@ViewBuilder
private func facePreview(_ expr: PokeExpression, size: CGFloat, idle: Bool = false, agitated: Bool = false) -> some View {
    ZStack {
        Circle().fill(Color(red: 1.0, green: 0.96, blue: 0.92))
            .frame(width: size, height: size)
        PokeFaceView(
            size: size,
            eyeOpenness: expr.eyeOpenness,
            eyeWidthScale: expr.eyeWidthScale,
            mouthCurve: expr.mouthCurve,
            mouthOpenness: expr.mouthOpenness,
            cheekBlush: expr.cheekBlush,
            allowIdleBehaviors: idle,
            agitated: agitated
        )
    }
}
