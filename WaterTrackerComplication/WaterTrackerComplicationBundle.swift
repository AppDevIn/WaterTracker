import SwiftUI
import WidgetKit

@main
struct WaterTrackerComplicationBundle: WidgetBundle {
    var body: some Widget {
        WaterTrackerComplicationPlaceholder()
    }
}

/// Placeholder widget so the bundle compiles. Replaced in Task 5.
struct WaterTrackerComplicationPlaceholder: Widget {
    let kind: String = "WaterTrackerComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PlaceholderProvider()) { entry in
            Text("💧")
        }
        .configurationDisplayName("WaterTracker")
        .description("Track your hydration.")
        .supportedFamilies([.accessoryCircular])
    }
}

private struct PlaceholderEntry: TimelineEntry {
    let date: Date
}

private struct PlaceholderProvider: TimelineProvider {
    func placeholder(in context: Context) -> PlaceholderEntry {
        PlaceholderEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (PlaceholderEntry) -> Void) {
        completion(PlaceholderEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PlaceholderEntry>) -> Void) {
        let entry = PlaceholderEntry(date: Date())
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(60 * 75))))
    }
}
