import SwiftUI
import WidgetKit

/// Renders the complication entry view, adapting layout per widget family.
struct ComplicationEntryView: View {
    let entry: ComplicationEntry

    @Environment(\.widgetFamily) var widgetFamily

    private var progress: Double {
        HydrationProgressCalculator.progressFraction(currentML: entry.currentML, goalML: entry.goalML)
    }

    /// Whether the user is meaningfully behind their expected pace right now, reusing the
    /// same pure logic that drives reminder timing (Shared/ReminderScheduling.swift) so the
    /// complication's ambient urgency signal always agrees with what triggers a notification.
    ///
    /// Note: watchOS complication "accessory" families often override custom tint colors to
    /// match the watch face's chosen accent, so tint alone isn't a reliable urgency signal -
    /// this also swaps the icon itself (drop.fill → exclamationmark drop) so the signal is
    /// visible regardless of tint-override behavior on a given watch face.
    private var isUrgent: Bool {
        guard entry.currentML < entry.goalML else { return false }
        return ReminderScheduling.isBehindPace(currentML: entry.currentML, now: entry.date, goalML: entry.goalML)
    }

    private var dropSymbolName: String {
        isUrgent ? "exclamationmark.circle.fill" : "drop.fill"
    }

    private var urgencyTint: Color {
        isUrgent ? .orange : .blue
    }

    var body: some View {
        switch widgetFamily {
        case .accessoryCircular:
            accessoryCircularView
        case .accessoryRectangular:
            accessoryRectangularView
        case .accessoryInline:
            accessoryInlineView
        case .accessoryCorner:
            accessoryCornerView
        default:
            fallbackView
        }
    }

    // MARK: - Family Views

    private var accessoryCircularView: some View {
        Gauge(value: progress) {
            Image(systemName: dropSymbolName)
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .tint(urgencyTint)
    }

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Gauge(value: progress) {
                EmptyView()
            }
            .gaugeStyle(.accessoryLinearCapacity)
            .tint(urgencyTint)

            Text("\(MLFormatter.formatted(entry.currentML)) / \(MLFormatter.formatted(entry.goalML))")
                .font(.caption2)
                .widgetAccentable()
        }
    }

    private var accessoryInlineView: some View {
        Text("\(isUrgent ? "⚠️" : "💧") \(MLFormatter.safeInt(entry.currentML))/\(MLFormatter.safeInt(entry.goalML)) mL")
    }

    private var accessoryCornerView: some View {
        Text("\(MLFormatter.safeInt(entry.currentML))")
            .font(.caption2)
            .widgetLabel {
                Gauge(value: progress) {
                    Text("mL")
                }
                .gaugeStyle(.accessoryLinearCapacity)
                .tint(urgencyTint)
            }
    }

    private var fallbackView: some View {
        Text("\(MLFormatter.formatted(entry.currentML)) / \(MLFormatter.formatted(entry.goalML))")
            .font(.caption2)
    }
}
