import Foundation

/// A single logged hydration intake event for today.
///
/// Persisted as a JSON-encoded `[HydrationLogEntry]` in the shared App Group UserDefaults
/// alongside `todayTotalML`. Cleared by the same midnight reset that zeroes the daily total.
struct HydrationLogEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let amountML: Double
    let drinkType: DrinkType

    init(id: UUID = UUID(), date: Date, amountML: Double, drinkType: DrinkType = .water) {
        self.id = id
        self.date = date
        self.amountML = amountML
        self.drinkType = drinkType
    }

    // MARK: - Backward-Compatible Decode

    /// Custom decoder that defaults `drinkType` to `.water` when the key is absent,
    /// preserving compatibility with data persisted before beverage-type support was added.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.date = try container.decode(Date.self, forKey: .date)
        self.amountML = try container.decode(Double.self, forKey: .amountML)
        self.drinkType = try container.decodeIfPresent(DrinkType.self, forKey: .drinkType) ?? .water
    }

    private enum CodingKeys: String, CodingKey {
        case id, date, amountML, drinkType
    }
}
