import Foundation

/// Utility for formatting millilitre values as human-readable strings.
enum MLFormatter {
    /// Formats a Double millilitre value as "<int> mL" (e.g. 750 mL).
    /// Rounds to the nearest integer before formatting.
    static func formatted(_ ml: Double) -> String {
        "\(safeInt(ml)) mL"
    }

    /// Rounds and converts to Int, guarding against NaN/infinite/out-of-range values.
    static func safeInt(_ ml: Double) -> Int {
        Int(exactly: ml.rounded()) ?? 0
    }
}
