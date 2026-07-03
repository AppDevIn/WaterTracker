import SwiftUI
import WidgetKit

/// The main WaterTracker complication widget definition.
struct WaterTrackerComplication: Widget {
    let kind: String = "com.studises.WaterTracker.complication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ComplicationProvider()) { entry in
            ComplicationEntryView(entry: entry)
                .widgetURL(URL(string: "watertracker://open"))
        }
        .configurationDisplayName("WaterTracker")
        .description("Shows today's hydration progress.")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline,
            .accessoryCorner
        ])
    }
}
