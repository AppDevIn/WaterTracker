import SwiftUI
import WidgetKit

/// Renders the complication entry view, adapting layout per widget family.
struct ComplicationEntryView: View {
    let entry: ComplicationEntry

    @Environment(\.widgetFamily) var widgetFamily

    private var progress: Double {
        guard entry.goalML > 0 else { return 0 }
        return min(max(entry.currentML / entry.goalML, 0), 1)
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
            Image(systemName: "drop.fill")
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Gauge(value: progress) {
                EmptyView()
            }
            .gaugeStyle(.accessoryLinearCapacity)

            Text("\(MLFormatter.formatted(entry.currentML)) / \(MLFormatter.formatted(entry.goalML))")
                .font(.caption2)
                .widgetAccentable()
        }
    }

    private var accessoryInlineView: some View {
        Text("💧 \(MLFormatter.safeInt(entry.currentML))/\(MLFormatter.safeInt(entry.goalML)) mL")
    }

    private var accessoryCornerView: some View {
        Text("\(MLFormatter.safeInt(entry.currentML))")
            .font(.caption2)
            .widgetLabel {
                Gauge(value: progress) {
                    Text("mL")
                }
                .gaugeStyle(.accessoryLinearCapacity)
            }
    }

    private var fallbackView: some View {
        Text("\(MLFormatter.formatted(entry.currentML)) / \(MLFormatter.formatted(entry.goalML))")
            .font(.caption2)
    }
}
