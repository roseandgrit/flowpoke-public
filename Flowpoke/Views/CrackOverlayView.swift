import SwiftUI

/// Path-drawn crack lines for disturbed and broken flow states
struct CrackOverlayView: View {
    let size: CGFloat
    let severity: Double   // 0.5 = subtle (disturbed), 1.0 = prominent (broken flow)
    let color: Color

    var body: some View {
        ZStack {
            // Glow layer behind cracks (blurred duplicate for visibility)
            crackCanvas(opacity: 0.5, extraWidth: 3)
                .blur(radius: 2)

            // Sharp crack lines on top
            crackCanvas(opacity: 1.0, extraWidth: 0)
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }

    private func crackCanvas(opacity glowOpacity: Double, extraWidth: CGFloat) -> some View {
        Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let radius = size / 2

            // Crack set 1: upper right impact
            if severity >= 0.5 {
                drawCrack(
                    context: context,
                    from: CGPoint(x: center.x + radius * 0.3, y: center.y - radius * 0.4),
                    segments: 4,
                    maxLength: radius * 0.7 * severity,
                    lineWidth: (severity >= 1.0 ? 2.5 : 2.0) + extraWidth,
                    opacity: glowOpacity
                )

                drawCrack(
                    context: context,
                    from: CGPoint(x: center.x - radius * 0.15, y: center.y + radius * 0.35),
                    segments: 3,
                    maxLength: radius * 0.6 * severity,
                    lineWidth: (severity >= 1.0 ? 2.5 : 2.0) + extraWidth,
                    opacity: glowOpacity
                )
            }

            // More cracks for broken flow
            if severity >= 1.0 {
                drawCrack(
                    context: context,
                    from: CGPoint(x: center.x - radius * 0.4, y: center.y - radius * 0.15),
                    segments: 5,
                    maxLength: radius * 0.8,
                    lineWidth: 2.5 + extraWidth,
                    opacity: glowOpacity
                )

                drawCrack(
                    context: context,
                    from: CGPoint(x: center.x + radius * 0.1, y: center.y + radius * 0.4),
                    segments: 4,
                    maxLength: radius * 0.7,
                    lineWidth: 2.0 + extraWidth,
                    opacity: glowOpacity
                )

                // Central spider crack
                drawCrack(
                    context: context,
                    from: CGPoint(x: center.x, y: center.y - radius * 0.1),
                    segments: 3,
                    maxLength: radius * 0.5,
                    lineWidth: 3.0 + extraWidth,
                    opacity: glowOpacity
                )
            }
        }
        .frame(width: size, height: size)
    }

    // MARK: - Draw Crack

    private func drawCrack(
        context: GraphicsContext,
        from start: CGPoint,
        segments: Int,
        maxLength: CGFloat,
        lineWidth: CGFloat,
        opacity: Double
    ) {
        var path = Path()
        path.move(to: start)

        var current = start
        let seedX = Double(start.x) * 7.3
        let seedY = Double(start.y) * 11.7

        for i in 0..<segments {
            let segmentLength = Double(maxLength) / Double(segments)
            let angle = seedX + seedY + Double(i) * 1.8
            let dx = Foundation.cos(angle) * segmentLength
            let dy = Foundation.sin(angle) * segmentLength
            let next = CGPoint(x: Double(current.x) + dx, y: Double(current.y) + dy)
            path.addLine(to: next)

            // Branch off for sub-cracks
            if i < segments - 1 {
                var branchPath = Path()
                branchPath.move(to: next)
                let branchAngle = angle + 0.8
                let branchLen = segmentLength * 0.6
                branchPath.addLine(to: CGPoint(
                    x: Double(next.x) + Foundation.cos(branchAngle) * branchLen,
                    y: Double(next.y) + Foundation.sin(branchAngle) * branchLen
                ))
                // Branches: white with color tint
                context.stroke(
                    branchPath,
                    with: .color(Color.white.opacity(0.7 * severity * opacity)),
                    lineWidth: lineWidth * 0.5
                )
            }

            current = next
        }

        // Main crack: bright white so it reads as glass fracture
        context.stroke(
            path,
            with: .color(Color.white.opacity(0.85 * severity * opacity)),
            lineWidth: lineWidth
        )
    }
}
