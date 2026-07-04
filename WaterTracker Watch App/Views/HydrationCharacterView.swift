import SwiftUI

/// Mood states for the hydration character face.
enum HydrationMood {
    case happy
    case worried
    case celebrating
}

/// A small expressive water-drop character with a face that reflects hydration mood.
/// The droplet is partially filled from the bottom proportional to `progress`, using
/// the progressive color interpolation from `HydrationColorInterpolation`.
struct HydrationCharacterView: View {

    /// Hydration progress (0.0–1.0).
    let progress: Double

    /// Current facial expression.
    let mood: HydrationMood

    /// Whether Reduce Motion is active (disables idle blink animation).
    let reduceMotion: Bool

    /// Overall size of the character (width & height).
    var size: CGFloat = 32

    @State private var blinkPhase: Bool = false

    /// Owns the blink loop's lifetime so swiping away and back to this page (which re-fires
    /// `onAppear`) can't stack up multiple concurrent blink loops all driving `blinkPhase`.
    @State private var blinkTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            // Droplet outline / unfilled region (light translucent)
            DropletShape()
                .fill(Color.white.opacity(0.18))
                .frame(width: size, height: size)

            // Filled portion from bottom (clipped by progress)
            DropletShape()
                .fill(filledColor)
                .frame(width: size, height: size)
                .clipShape(FillClipShape(progress: progress))

            // Droplet stroke outline
            DropletShape()
                .stroke(Color.white.opacity(0.5), lineWidth: 1)
                .frame(width: size, height: size)

            // Face (eyes + mouth)
            faceView
                .frame(width: size, height: size)
        }
        .onAppear {
            if !reduceMotion {
                startBlinkTimer()
            }
        }
        .onDisappear {
            blinkTask?.cancel()
            blinkTask = nil
        }
    }

    // MARK: - Fill Color

    private var filledColor: Color {
        let (r, g, b) = HydrationColorInterpolation.waterColorComponents(forProgress: progress)
        return Color(red: r, green: g, blue: b)
    }

    // MARK: - Face

    @ViewBuilder
    private var faceView: some View {
        Canvas { context, canvasSize in
            let midX = canvasSize.width / 2
            // Position eyes in the upper-middle of the droplet body (slightly above center)
            let eyeY = canvasSize.height * 0.42
            let eyeSpacing = canvasSize.width * 0.16
            let eyeWidth: CGFloat = canvasSize.width * 0.08
            let eyeHeight: CGFloat = canvasSize.height * 0.09

            // Blink scaling (when blinkPhase is true, flatten eyes)
            let eyeScaleY: CGFloat = blinkPhase ? 0.15 : 1.0

            switch mood {
            case .happy, .worried:
                // Eyes: small dark ellipses
                let leftEyeRect = CGRect(
                    x: midX - eyeSpacing - eyeWidth / 2,
                    y: eyeY - (eyeHeight * eyeScaleY) / 2,
                    width: eyeWidth,
                    height: eyeHeight * eyeScaleY
                )
                let rightEyeRect = CGRect(
                    x: midX + eyeSpacing - eyeWidth / 2,
                    y: eyeY - (eyeHeight * eyeScaleY) / 2,
                    width: eyeWidth,
                    height: eyeHeight * eyeScaleY
                )
                context.fill(Path(ellipseIn: leftEyeRect), with: .color(.black.opacity(0.75)))
                context.fill(Path(ellipseIn: rightEyeRect), with: .color(.black.opacity(0.75)))

            case .celebrating:
                // Happy closed eyes (^ arcs)
                let arcWidth = eyeWidth * 1.5
                let leftArcCenter = CGPoint(x: midX - eyeSpacing, y: eyeY)
                let rightArcCenter = CGPoint(x: midX + eyeSpacing, y: eyeY)

                var leftArc = Path()
                leftArc.addArc(
                    center: leftArcCenter,
                    radius: arcWidth,
                    startAngle: .degrees(200),
                    endAngle: .degrees(340),
                    clockwise: false
                )
                context.stroke(leftArc, with: .color(.black.opacity(0.75)), lineWidth: 1.2)

                var rightArc = Path()
                rightArc.addArc(
                    center: rightArcCenter,
                    radius: arcWidth,
                    startAngle: .degrees(200),
                    endAngle: .degrees(340),
                    clockwise: false
                )
                context.stroke(rightArc, with: .color(.black.opacity(0.75)), lineWidth: 1.2)
            }

            // Mouth
            let mouthY = canvasSize.height * 0.58
            let mouthWidth = canvasSize.width * 0.22

            var mouthPath = Path()
            switch mood {
            case .happy:
                // Simple upward smile arc
                mouthPath.addArc(
                    center: CGPoint(x: midX, y: mouthY - mouthWidth * 0.2),
                    radius: mouthWidth,
                    startAngle: .degrees(20),
                    endAngle: .degrees(160),
                    clockwise: true
                )
            case .worried:
                // Downward frown arc
                mouthPath.addArc(
                    center: CGPoint(x: midX, y: mouthY + mouthWidth * 0.5),
                    radius: mouthWidth,
                    startAngle: .degrees(200),
                    endAngle: .degrees(340),
                    clockwise: true
                )
            case .celebrating:
                // Bigger upward smile
                mouthPath.addArc(
                    center: CGPoint(x: midX, y: mouthY - mouthWidth * 0.3),
                    radius: mouthWidth * 1.2,
                    startAngle: .degrees(15),
                    endAngle: .degrees(165),
                    clockwise: true
                )
            }
            context.stroke(mouthPath, with: .color(.black.opacity(0.75)), lineWidth: 1.2)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Blink Timer

    private func startBlinkTimer() {
        // Schedule periodic blinks using a repeating async task, explicitly main-actor-isolated
        // since it mutates @State and drives withAnimation.
        blinkTask = Task { @MainActor in
            while !Task.isCancelled {
                // Wait 3–5 seconds between blinks
                try? await Task.sleep(nanoseconds: UInt64.random(in: 3_000_000_000...5_000_000_000))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.08)) {
                    blinkPhase = true
                }
                try? await Task.sleep(nanoseconds: 150_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.08)) {
                    blinkPhase = false
                }
            }
        }
    }
}

// MARK: - Droplet Shape

/// A clean water-drop silhouette using a Bezier path.
/// Roughly 1:1.3 aspect ratio (slightly taller than wide), pointed at the top,
/// rounded at the bottom.
private struct DropletShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let midX = rect.midX

        // The tip is at the top center, the body is the lower ~75% as a rounded bulge
        var path = Path()

        // Start at the tip
        let tipY = rect.minY + h * 0.08
        path.move(to: CGPoint(x: midX, y: tipY))

        // Left curve from tip down to the widest point, then rounding to the bottom
        path.addCurve(
            to: CGPoint(x: rect.minX + w * 0.12, y: rect.minY + h * 0.62),
            control1: CGPoint(x: midX - w * 0.02, y: tipY + h * 0.08),
            control2: CGPoint(x: rect.minX + w * 0.1, y: rect.minY + h * 0.38)
        )

        // Left side to bottom
        path.addCurve(
            to: CGPoint(x: midX, y: rect.minY + h * 0.94),
            control1: CGPoint(x: rect.minX + w * 0.12, y: rect.minY + h * 0.82),
            control2: CGPoint(x: rect.minX + w * 0.3, y: rect.minY + h * 0.94)
        )

        // Right side from bottom back up
        path.addCurve(
            to: CGPoint(x: rect.minX + w * 0.88, y: rect.minY + h * 0.62),
            control1: CGPoint(x: rect.minX + w * 0.7, y: rect.minY + h * 0.94),
            control2: CGPoint(x: rect.minX + w * 0.88, y: rect.minY + h * 0.82)
        )

        // Right curve back to tip
        path.addCurve(
            to: CGPoint(x: midX, y: tipY),
            control1: CGPoint(x: rect.minX + w * 0.9, y: rect.minY + h * 0.38),
            control2: CGPoint(x: midX + w * 0.02, y: tipY + h * 0.08)
        )

        path.closeSubpath()
        return path
    }
}

// MARK: - Fill Clip Shape

/// Clips the filled portion to show only the bottom `progress` fraction of the container.
private struct FillClipShape: Shape {
    let progress: Double

    func path(in rect: CGRect) -> Path {
        let clampedProgress = min(max(progress, 0.0), 1.0)
        let fillHeight = rect.height * clampedProgress
        return Path(CGRect(
            x: rect.minX,
            y: rect.maxY - fillHeight,
            width: rect.width,
            height: fillHeight
        ))
    }
}

#if DEBUG
struct HydrationCharacterView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 12) {
            HydrationCharacterView(progress: 0.3, mood: .worried, reduceMotion: false)
            HydrationCharacterView(progress: 0.6, mood: .happy, reduceMotion: false)
            HydrationCharacterView(progress: 1.0, mood: .celebrating, reduceMotion: false)
        }
    }
}
#endif
