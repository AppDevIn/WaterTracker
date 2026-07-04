import Foundation

/// Beverage types with evidence-based hydration multipliers.
///
/// For moderate intake, coffee and tea do NOT meaningfully dehydrate — their water content
/// offsets caffeine's mild diuretic effect, making them effectively equivalent to plain water
/// for net hydration. Only alcohol has a significantly reduced effective hydration contribution.
///
/// Pure, framework-free value type — lives in `Shared/` for use by all targets.
enum DrinkType: String, Codable, CaseIterable {
    case water
    case coffee
    case tea
    case sportsDrink
    case alcohol

    /// User-facing display name.
    var displayName: String {
        switch self {
        case .water: return "Water"
        case .coffee: return "Coffee"
        case .tea: return "Tea"
        case .sportsDrink: return "Sports Drink"
        case .alcohol: return "Alcohol"
        }
    }

    /// SF Symbol name for compact icon display.
    var systemImageName: String {
        switch self {
        case .water: return "drop.fill"
        case .coffee: return "cup.and.saucer.fill"
        case .tea: return "leaf.fill"
        case .sportsDrink: return "figure.run"
        case .alcohol: return "wineglass.fill"
        }
    }

    /// Net hydration multiplier applied to the raw intake amount.
    ///
    /// - Water/Coffee/Tea/Sports Drink: 1.0 (full hydration credit)
    /// - Alcohol: 0.5 (dose-dependent diuretic; conservative single multiplier)
    var hydrationMultiplier: Double {
        switch self {
        case .water: return 1.0
        case .coffee: return 1.0
        case .tea: return 1.0
        case .sportsDrink: return 1.0
        case .alcohol: return 0.5
        }
    }
}
