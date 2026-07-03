import SwiftUI

/// Circular progress ring showing today's hydration intake versus the goal.
struct HydrationRingView: View {

    /// Progress fraction (0.0–1.0), already clamped by the caller.
    let progress: Double

    /// Current intake in millilitres.
    let currentML: Double

    /// Daily goal in millilitres.
    let goalML: Double

    private let lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            // Background ring (full circle, grey)
            Circle()
                .stroke(Color.gray.opacity(0.3), lineWidth: lineWidth)

            // Foreground progress arc (blue, trimmed)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.blue, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))

            // Centre content
            VStack(spacing: 2) {
                Image(systemName: "drop.fill")
                    .foregroundColor(.blue)
                    .font(.title3)

                Text("\(MLFormatter.formatted(currentML)) / \(MLFormatter.formatted(goalML))")
                    .font(.caption2)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(4)
    }
}

#if DEBUG
struct HydrationRingView_Previews: PreviewProvider {
    static var previews: some View {
        HydrationRingView(progress: 0.45, currentML: 900, goalML: 2000)
    }
}
#endif
