import SwiftUI

/// GPU-efficient sparkle particle system using Canvas + TimelineView
struct OrbSparkleView: View {
    let count: Int
    let color: Color
    let orbSize: CGFloat
    let erratic: Bool

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let maxRadius = orbSize * 0.42  // Keep sparkles inside the orb

                for i in 0..<count {
                    let seed = Double(i)
                    let sparkle = sparklePosition(
                        index: seed,
                        time: time,
                        center: center,
                        maxRadius: maxRadius
                    )

                    // Sparkle size pulses
                    let basePulse = sin(time * 2.0 + seed * 1.7) * 0.5 + 0.5
                    let sparkleSize = (2.0 + basePulse * 2.5) * (orbSize / 64.0)

                    // Opacity based on pulse and erratic mode
                    var opacity = 0.4 + basePulse * 0.6
                    if erratic {
                        // Flickering effect for disturbed/broken states
                        let flicker = sin(time * 8.0 + seed * 3.1) * 0.5 + 0.5
                        opacity *= flicker
                    }

                    // Draw the sparkle as a 4-pointed star
                    drawSparkle(
                        context: context,
                        at: sparkle,
                        size: sparkleSize,
                        opacity: opacity,
                        color: color
                    )
                }
            }
        }
        .frame(width: orbSize, height: orbSize)
        .allowsHitTesting(false)
    }

    // MARK: - Sparkle Position

    private func sparklePosition(
        index: Double,
        time: Double,
        center: CGPoint,
        maxRadius: CGFloat
    ) -> CGPoint {
        // Each sparkle orbits at a different radius and speed
        let baseAngle = index * 2.39996  // Golden angle for even distribution
        let orbitRadius = maxRadius * (0.3 + CGFloat(fmod(index * 0.618, 1.0)) * 0.7)

        let speed = erratic ? (1.5 + index * 0.3) : (0.3 + index * 0.15)
        let angle = baseAngle + time * speed

        // Add sine-wave wobble for organic feel
        let wobbleX = sin(time * 0.7 + index * 2.1) * maxRadius * 0.12
        let wobbleY = cos(time * 0.9 + index * 1.3) * maxRadius * 0.12

        let x = center.x + cos(angle) * orbitRadius + wobbleX
        let y = center.y + sin(angle) * orbitRadius + wobbleY

        return CGPoint(x: x, y: y)
    }

    // MARK: - Draw Sparkle

    private func drawSparkle(
        context: GraphicsContext,
        at point: CGPoint,
        size: CGFloat,
        opacity: Double,
        color: Color
    ) {
        // 4-pointed star shape
        var path = Path()
        let armLength = size
        let armWidth = size * 0.25

        // Vertical arm
        path.move(to: CGPoint(x: point.x, y: point.y - armLength))
        path.addLine(to: CGPoint(x: point.x + armWidth, y: point.y))
        path.addLine(to: CGPoint(x: point.x, y: point.y + armLength))
        path.addLine(to: CGPoint(x: point.x - armWidth, y: point.y))
        path.closeSubpath()

        // Horizontal arm
        path.move(to: CGPoint(x: point.x - armLength, y: point.y))
        path.addLine(to: CGPoint(x: point.x, y: point.y + armWidth))
        path.addLine(to: CGPoint(x: point.x + armLength, y: point.y))
        path.addLine(to: CGPoint(x: point.x, y: point.y - armWidth))
        path.closeSubpath()

        context.fill(path, with: .color(color.opacity(opacity)))

        // Center dot for extra brightness
        let dotSize = size * 0.4
        let dotRect = CGRect(
            x: point.x - dotSize / 2,
            y: point.y - dotSize / 2,
            width: dotSize,
            height: dotSize
        )
        context.fill(Ellipse().path(in: dotRect), with: .color(.white.opacity(opacity * 0.8)))
    }
}
