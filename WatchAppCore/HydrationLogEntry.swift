import Foundation

/// A single logged hydration intake event for today.
///
/// Persisted as a JSON-encoded `[HydrationLogEntry]` in the shared App Group UserDefaults
/// alongside `todayTotalML`. Cleared by the same midnight reset that zeroes the daily total.
struct HydrationLogEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let amountML: Double

    init(id: UUID = UUID(), date: Date, amountML: Double) {
        self.id = id
        self.date = date
        self.amountML = amountML
    }
}
