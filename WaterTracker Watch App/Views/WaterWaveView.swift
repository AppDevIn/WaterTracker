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

    /// When true, a brief sparkle celebration overlay is shown (goal just reached).
    var showCelebration: Bool = false

    /// Optional pace status text shown as a small caption below the mL text.
    var paceStatusText: String? = nil

    /// Whether the user is currently behind their expected hydration pace.
    var isBehindPace: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    /// Combined condition: freeze all continuous animation when either Reduce Motion
    /// or Always-On Display (luminance reduced) is active.
    private var animationsDisabled: Bool { reduceMotion || isLuminanceReduced }

    var body: some View {
        Group {
            if animationsDisabled {
                // Static render — no continuous animation, flat liquid surface
                waveCanvas(phase: 0, waveAmplitude: 0)
            } else {
                TimelineView(.animation) { timeline in
                    waveCanvas(
                        phase: timeline.date.timeIntervalSinceReferenceDate,
                        waveAmplitude: 1.0
                    )
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.black.opacity(0.3))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }

    // MARK: - Always-On Display Color

    /// A fixed, contrast-tested blue used for the AOD flat fill and the character, independent
    /// of the vivid progress-interpolated hue. A linear dim-down of that hue was tried first,
    /// but it disproportionately crushed the already-dark high-progress end (contrast ratio
    /// against the background dropped to ~1.8:1 - illegible for a display whose whole purpose
    /// is legibility). Progress is still fully conveyed via fill height, not fill color, in AOD.
    private static let aodFillColor = Color(red: 0.30, green: 0.50, blue: 0.80)

    // MARK: - Mood

    private var currentMood: HydrationMood {
        if showCelebration {
            return .celebrating
        } else if isBehindPace {
            return .worried
        } else {
            return .happy
        }
    }

    // MARK: - Extracted Canvas + Overlays

    private func waveCanvas(phase: Double, waveAmplitude: Double) -> some View {
        Canvas { context, size in
            let waterHeight = size.height * progress

            // Derive colors from the interpolated progress color
            let (r, g, b) = HydrationColorInterpolation.waterColorComponents(forProgress: progress)

            if isLuminanceReduced {
                // AOD: single flat, fixed-contrast color — strong contrast, no gradient subtlety.
                // Deliberately NOT derived from the progress-interpolated hue (see aodFillColor).
                let flatPath = wavePath(
                    in: size,
                    waterHeight: waterHeight,
                    phase: 0,
                    amplitude: 0,
                    frequency: 2.5
                )
                context.fill(flatPath, with: .color(Self.aodFillColor))
            } else {
                let baseColor = Color(red: r, green: g, blue: b)
                let lighterColor = Color(red: min(r + 0.1, 1.0), green: min(g + 0.1, 1.0), blue: min(b + 0.05, 1.0))

                // Layer 1: slightly lighter wave (behind)
                let wave1 = wavePath(
                    in: size,
                    waterHeight: waterHeight,
                    phase: phase * 1.5,
                    amplitude: 4 * waveAmplitude,
                    frequency: 2.5
                )
                context.fill(wave1, with: .linearGradient(
                    Gradient(colors: [lighterColor.opacity(0.7), baseColor.opacity(0.8)]),
                    startPoint: CGPoint(x: size.width / 2, y: size.height - waterHeight),
                    endPoint: CGPoint(x: size.width / 2, y: size.height)
                ))

                // Layer 2: full-strength wave (in front)
                let wave2 = wavePath(
                    in: size,
                    waterHeight: waterHeight,
                    phase: phase * 2.0 + 1.2,
                    amplitude: 3 * waveAmplitude,
                    frequency: 3.0
                )
                context.fill(wave2, with: .linearGradient(
                    Gradient(colors: [lighterColor.opacity(0.85), baseColor]),
                    startPoint: CGPoint(x: size.width / 2, y: size.height - waterHeight),
                    endPoint: CGPoint(x: size.width / 2, y: size.height)
                ))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(alignment: .center) {
            VStack(spacing: 2) {
                HydrationCharacterView(
                    progress: progress,
                    mood: currentMood,
                    animationsDisabled: animationsDisabled,
                    fillColorOverride: isLuminanceReduced ? Self.aodFillColor : nil,
                    size: 30
                )
                Text("\(MLFormatter.formatted(currentML)) / \(MLFormatter.formatted(goalML))")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                if let paceStatusText {
                    Text(paceStatusText)
                        .font(.caption2)
                        .foregroundColor(.white)
                        .opacity(0.85)
                }
            }
            .shadow(color: .black.opacity(0.4), radius: 2, x: 0, y: 1)
        }
        .overlay {
            // Suppress sparkle entirely in AOD (fine decorative detail not meaningful on dimmed display)
            if showCelebration && !isLuminanceReduced {
                CelebrationSparkleOverlay(reduceMotion: reduceMotion)
            }
        }
    }

    // MARK: - Accessibility

    private var accessibilityDescription: String {
        let current = MLFormatter.safeInt(currentML)
        let goal = MLFormatter.safeInt(goalML)
        let percent = goalML > 0 ? Int((currentML / goalML * 100).rounded()) : 0

        var description = "\(current) of \(goal) millilitres, \(percent) percent of daily goal"

        if let paceStatusText {
            description += ", \(paceStatusText)"
        }

        return description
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

// MARK: - Celebration Sparkle Overlay

/// A brief animated sparkle effect using simple SwiftUI primitives.
/// Renders a handful of small sparkle particles that fade in/out with random offsets.
/// When `reduceMotion` is true, particles render statically at full opacity with no animation.
private struct CelebrationSparkleOverlay: View {

    let reduceMotion: Bool

    @State private var animate = false

    /// Fixed particle positions (normalised 0…1 within container) for deterministic layout.
    private let particles: [(x: Double, y: Double, delay: Double)] = [
        (0.2, 0.3, 0.0),
        (0.75, 0.25, 0.1),
        (0.5, 0.15, 0.2),
        (0.3, 0.6, 0.15),
        (0.8, 0.55, 0.05),
        (0.15, 0.8, 0.25),
        (0.65, 0.75, 0.12),
        (0.45, 0.45, 0.08),
    ]

    var body: some View {
        GeometryReader { geo in
            ForEach(0..<particles.count, id: \.self) { index in
                let p = particles[index]
                Image(systemName: "sparkle")
                    .font(.system(size: 10))
                    .foregroundColor(.yellow)
                    .opacity(reduceMotion ? 1.0 : (animate ? 1.0 : 0.0))
                    .scaleEffect(reduceMotion ? 1.0 : (animate ? 1.2 : 0.3))
                    .rotationEffect(reduceMotion ? .zero : .degrees(animate ? 30 : -30))
                    .position(
                        x: geo.size.width * p.x,
                        y: geo.size.height * p.y
                    )
                    .animation(
                        reduceMotion ? nil : .easeInOut(duration: 0.7)
                            .repeatCount(3, autoreverses: true)
                            .delay(p.delay),
                        value: animate
                    )
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            if !reduceMotion {
                animate = true
            }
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
