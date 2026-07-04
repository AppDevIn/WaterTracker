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

    /// Whether continuous animation (the idle blink) should be suppressed - true for either
    /// Reduce Motion or Always-On Display. Computed once by the caller (WaterWaveView), which
    /// already reads both relevant environment values - this view does not re-read
    /// `isLuminanceReduced` itself, to avoid two sources of truth for the same condition.
    let animationsDisabled: Bool

    /// When non-nil (AOD), overrides the progress-interpolated fill color with a fixed,
    /// contrast-safe color instead - see `WaterWaveView.aodFillColor` for why.
    var fillColorOverride: Color? = nil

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
            if !animationsDisabled {
                startBlinkTimer()
            }
        }
        .onDisappear {
            blinkTask?.cancel()
            blinkTask = nil
        }
        .onChange(of: animationsDisabled) { disabled in
            // React to AOD engaging/disengaging (or Reduce Motion toggling) mid-session, not
            // just at appear/disappear - a wrist-down AOD transition is a normal, frequent
            // event while this view stays on screen, unlike a one-off accessibility toggle.
            // Single-parameter onChange(of:perform:) deliberately used - the newer two-
            // parameter (oldValue, newValue) overload requires watchOS 10+, and this project
            // targets watchOS 9.0.
            if disabled {
                blinkTask?.cancel()
                blinkTask = nil
                blinkPhase = false
            } else if blinkTask == nil {
                startBlinkTimer()
            }
        }
    }

    // MARK: - Fill Color

    private var filledColor: Color {
        if let fillColorOverride {
            return fillColorOverride
        }
        let (r, g, b) = HydrationColorInterpolation.waterColorComponents(forProgress: progress)
        return Color(red: r, green: g, blue: b)
    }

    // MARK: - Face

    @ViewBuilder
    private var faceView: some View {
        Canvas { context, canvasSize in
            let midX = canvasSize.width / 2
            let eyeY = canvasSize.height * 0.40
            let eyeSpacing = canvasSize.width * 0.15
            let eyeSize: CGFloat = canvasSize.width * 0.11

            // Blink scaling (when blinkPhase is true, flatten eyes)
            let eyeScaleY: CGFloat = blinkPhase ? 0.15 : 1.0

            switch mood {
            case .happy, .worried:
                // Eyes: small dark filled circles, clearly separated dots.
                let leftEyeRect = CGRect(
                    x: midX - eyeSpacing - eyeSize / 2,
                    y: eyeY - (eyeSize * eyeScaleY) / 2,
                    width: eyeSize,
                    height: eyeSize * eyeScaleY
                )
                let rightEyeRect = CGRect(
                    x: midX + eyeSpacing - eyeSize / 2,
                    y: eyeY - (eyeSize * eyeScaleY) / 2,
                    width: eyeSize,
                    height: eyeSize * eyeScaleY
                )
                context.fill(Path(ellipseIn: leftEyeRect), with: .color(.black.opacity(0.8)))
                context.fill(Path(ellipseIn: rightEyeRect), with: .color(.black.opacity(0.8)))

            case .celebrating:
                // Closed happy eyes: two short upward-curving strokes (^ ^).
                let halfWidth = eyeSize * 0.55
                for centerX in [midX - eyeSpacing, midX + eyeSpacing] {
                    var arc = Path()
                    arc.move(to: CGPoint(x: centerX - halfWidth, y: eyeY + eyeSize * 0.15))
                    arc.addQuadCurve(
                        to: CGPoint(x: centerX + halfWidth, y: eyeY + eyeSize * 0.15),
                        control: CGPoint(x: centerX, y: eyeY - eyeSize * 0.55)
                    )
                    context.stroke(arc, with: .color(.black.opacity(0.8)), lineWidth: 1.3)
                }
            }

            // Mouth: a single small quadratic curve - predictable at tiny sizes, unlike a
            // large-radius arc (an earlier version used addArc here and it rendered as an
            // oversized blob dominating the droplet rather than a small subtle mouth).
            let mouthY = canvasSize.height * 0.60
            let mouthHalfWidth = canvasSize.width * 0.13

            var mouthPath = Path()
            switch mood {
            case .happy:
                // Gentle upward smile: control point below the endpoints.
                mouthPath.move(to: CGPoint(x: midX - mouthHalfWidth, y: mouthY))
                mouthPath.addQuadCurve(
                    to: CGPoint(x: midX + mouthHalfWidth, y: mouthY),
                    control: CGPoint(x: midX, y: mouthY + canvasSize.height * 0.09)
                )
            case .worried:
                // Gentle downward frown: control point above the endpoints.
                mouthPath.move(to: CGPoint(x: midX - mouthHalfWidth * 0.7, y: mouthY + canvasSize.height * 0.03))
                mouthPath.addQuadCurve(
                    to: CGPoint(x: midX + mouthHalfWidth * 0.7, y: mouthY + canvasSize.height * 0.03),
                    control: CGPoint(x: midX, y: mouthY - canvasSize.height * 0.06)
                )
            case .celebrating:
                // Bigger, wider smile.
                mouthPath.move(to: CGPoint(x: midX - mouthHalfWidth * 1.3, y: mouthY - canvasSize.height * 0.02))
                mouthPath.addQuadCurve(
                    to: CGPoint(x: midX + mouthHalfWidth * 1.3, y: mouthY - canvasSize.height * 0.02),
                    control: CGPoint(x: midX, y: mouthY + canvasSize.height * 0.15)
                )
            }
            context.stroke(mouthPath, with: .color(.black.opacity(0.8)), lineWidth: 1.4)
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
            HydrationCharacterView(progress: 0.3, mood: .worried, animationsDisabled: false)
            HydrationCharacterView(progress: 0.6, mood: .happy, animationsDisabled: false)
            HydrationCharacterView(progress: 1.0, mood: .celebrating, animationsDisabled: false)
        }
    }
}
#endif
