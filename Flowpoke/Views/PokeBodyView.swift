import SwiftUI

/// Programmatic cloud body for Poke.
/// The silhouette is a deterministic path tuned to match the reference cloud proportions.
struct PokeBodyView: View {
    let size: CGFloat
    let tension: CGFloat  // 0 = relaxed, 1 = contracted/tense

    private var clampedTension: CGFloat {
        min(max(tension, 0), 1)
    }

    var body: some View {
        ZStack {
            PokeCloudShape(tension: clampedTension)
                .fill(bodyGradient)
                .overlay(
                    PokeCloudShape(tension: clampedTension)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.45),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                )
                .overlay(
                    PokeCloudShape(tension: clampedTension)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.clear,
                                    Color(red: 0.90, green: 0.85, blue: 0.80).opacity(0.20)
                                ],
                                startPoint: .center,
                                endPoint: .bottom
                            )
                        )
                )
                // Soft edge bloom so the contour feels fluffy, not cut-out.
                .shadow(
                    color: Color.white.opacity(0.35),
                    radius: size * 0.030,
                    y: -size * 0.008
                )
                .shadow(color: Color.black.opacity(0.08), radius: size * 0.035, y: size * 0.018)
        }
        .frame(width: size, height: size)
    }

    // MARK: - Gradient

    private var bodyGradient: RadialGradient {
        RadialGradient(
            colors: [
                Color(red: 1.0, green: 0.99, blue: 0.99),
                Color(red: 0.98, green: 0.96, blue: 0.99),
                Color(red: 0.94, green: 0.91, blue: 0.97)
            ],
            center: .init(x: 0.49, y: 0.30),
            startRadius: 0,
            endRadius: size * 0.55
        )
    }
}

private struct PokeCloudShape: Shape {
    var tension: CGFloat

    var animatableData: CGFloat {
        get { tension }
        set { tension = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let t = min(max(tension, 0), 1)
        let sx = 1.0 - t * 0.030
        let sy = 1.0 - t * 0.050

        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let base = CGPoint(
                x: rect.minX + rect.width * x,
                y: rect.minY + rect.height * y
            )

            let cx = rect.midX
            let cy = rect.midY + rect.height * 0.03
            return CGPoint(
                x: cx + (base.x - cx) * sx,
                y: cy + (base.y - cy) * sy
            )
        }

        var path = Path()
        path.move(to: p(0.17, 0.73))

        // Left side: broad shoulder with gentle cloud roundness.
        path.addCurve(to: p(0.10, 0.57), control1: p(0.12, 0.69), control2: p(0.09, 0.62))
        path.addCurve(to: p(0.16, 0.40), control1: p(0.10, 0.50), control2: p(0.11, 0.44))

        // Top cloud scallops (left bump -> crown -> tuft).
        path.addCurve(to: p(0.31, 0.26), control1: p(0.19, 0.33), control2: p(0.25, 0.27))
        path.addCurve(to: p(0.49, 0.20), control1: p(0.37, 0.23), control2: p(0.43, 0.20))
        path.addCurve(to: p(0.66, 0.23), control1: p(0.56, 0.14), control2: p(0.62, 0.15))
        path.addCurve(to: p(0.79, 0.35), control1: p(0.72, 0.25), control2: p(0.77, 0.29))

        // Right side with small side nub.
        path.addCurve(to: p(0.88, 0.51), control1: p(0.85, 0.39), control2: p(0.89, 0.45))
        path.addCurve(to: p(0.79, 0.68), control1: p(0.89, 0.59), control2: p(0.85, 0.66))

        // Bottom contour with subtle paw humps, still mostly cloud.
        path.addCurve(to: p(0.67, 0.75), control1: p(0.75, 0.73), control2: p(0.71, 0.76))
        path.addCurve(to: p(0.53, 0.79), control1: p(0.63, 0.76), control2: p(0.58, 0.79))
        path.addCurve(to: p(0.38, 0.78), control1: p(0.47, 0.80), control2: p(0.42, 0.79))
        path.addCurve(to: p(0.24, 0.79), control1: p(0.33, 0.76), control2: p(0.28, 0.80))
        path.addCurve(to: p(0.17, 0.73), control1: p(0.20, 0.78), control2: p(0.18, 0.74))

        path.closeSubpath()
        return path
    }
}

// MARK: - Preview

#Preview("Cloud Body") {
    VStack(spacing: 20) {
        HStack(spacing: 20) {
            ZStack {
                Circle().fill(Color.gray.opacity(0.2)).frame(width: 65, height: 65)
                PokeBodyView(size: 52, tension: 0.2)
            }
            ZStack {
                Circle().fill(Color.gray.opacity(0.2)).frame(width: 44, height: 44)
                PokeBodyView(size: 35, tension: 0.4)
            }
        }

        HStack(spacing: 15) {
            ForEach([0.0, 0.3, 0.5, 0.8, 1.0], id: \.self) { t in
                VStack {
                    PokeBodyView(size: 52, tension: t)
                    Text("\(t, specifier: "%.1f")")
                        .font(.caption2).foregroundColor(.secondary)
                }
            }
        }
    }
    .padding(40)
    .background(Color.black.opacity(0.85))
}
