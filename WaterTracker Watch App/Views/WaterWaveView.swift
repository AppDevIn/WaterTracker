import SwiftUI

/// Animated floating water visualization that shows today's hydration progress
/// as a rising liquid level with continuously undulating wave surfaces.
struct WaterWaveView: View {

    /// Progress fraction (0.0–1.0), clamped by the caller.
    let progress: Double

    /// Current intake in millilitres.
    let currentML: Double

    /// Daily goal in millilitres.
    let goalML: Double

    var body: some View {
        TimelineView(.animation) { timeline in
            let phase = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                // Draw two overlapping wave layers for organic look
                let waterHeight = size.height * progress

                // Layer 1: darker wave (behind)
                let wave1 = wavePath(
                    in: size,
                    waterHeight: waterHeight,
                    phase: phase * 1.5,
                    amplitude: 4,
                    frequency: 2.5
                )
                context.fill(wave1, with: .linearGradient(
                    Gradient(colors: [.cyan.opacity(0.6), .blue.opacity(0.7)]),
                    startPoint: CGPoint(x: size.width / 2, y: size.height - waterHeight),
                    endPoint: CGPoint(x: size.width / 2, y: size.height)
                ))

                // Layer 2: lighter wave (in front)
                let wave2 = wavePath(
                    in: size,
                    waterHeight: waterHeight,
                    phase: phase * 2.0 + 1.2,
                    amplitude: 3,
                    frequency: 3.0
                )
                context.fill(wave2, with: .linearGradient(
                    Gradient(colors: [.cyan.opacity(0.8), .blue.opacity(0.9)]),
                    startPoint: CGPoint(x: size.width / 2, y: size.height - waterHeight),
                    endPoint: CGPoint(x: size.width / 2, y: size.height)
                ))
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(alignment: .center) {
                VStack(spacing: 2) {
                    Image(systemName: "drop.fill")
                        .foregroundColor(.white)
                        .font(.title3)
                    Text("\(MLFormatter.formatted(currentML)) / \(MLFormatter.formatted(goalML))")
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                }
                .shadow(color: .black.opacity(0.4), radius: 2, x: 0, y: 1)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.black.opacity(0.3))
        )
    }

    // MARK: - Wave Path Generation

    /// Creates a sine-wave-based path representing the liquid surface, filled to the bottom.
    private func wavePath(
        in size: CGSize,
        waterHeight: Double,
        phase: Double,
        amplitude: Double,
        frequency: Double
    ) -> Path {
        Path { path in
            let waterY = size.height - waterHeight
            let step: CGFloat = 2

            path.move(to: CGPoint(x: 0, y: waterY))

            var x: CGFloat = 0
            while x <= size.width {
                let relativeX = x / size.width
                let sineValue = sin((relativeX * frequency * .pi * 2) + phase)
                let y = waterY + sineValue * amplitude
                path.addLine(to: CGPoint(x: x, y: y))
                x += step
            }

            // Close path along the bottom
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.closeSubpath()
        }
    }
}

#if DEBUG
struct WaterWaveView_Previews: PreviewProvider {
    static var previews: some View {
        WaterWaveView(progress: 0.45, currentML: 900, goalML: 2000)
            .frame(width: 180, height: 180)
    }
}
#endif
