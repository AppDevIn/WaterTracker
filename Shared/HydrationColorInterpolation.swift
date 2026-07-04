import Foundation

/// Pure, framework-free color interpolation for the progressive water visualization.
/// Linearly interpolates between a light sky-blue (at 0% progress) and a deep rich blue (at 100% progress).
enum HydrationColorInterpolation {

    // Light sky-blue endpoint (progress = 0.0)
    private static let lightRed: Double = 0.68
    private static let lightGreen: Double = 0.85
    private static let lightBlue: Double = 0.98

    // Deep rich blue endpoint (progress >= 1.0)
    private static let darkRed: Double = 0.0
    private static let darkGreen: Double = 0.25
    private static let darkBlue: Double = 0.65

    /// Returns RGB components (each 0.0–1.0) for the given hydration progress.
    /// Progress is clamped to [0.0, 1.0] — values outside that range do not extrapolate.
    static func waterColorComponents(forProgress progress: Double) -> (red: Double, green: Double, blue: Double) {
        let t = min(max(progress, 0.0), 1.0)

        let red = lightRed + (darkRed - lightRed) * t
        let green = lightGreen + (darkGreen - lightGreen) * t
        let blue = lightBlue + (darkBlue - lightBlue) * t

        return (red: red, green: green, blue: blue)
    }
}
