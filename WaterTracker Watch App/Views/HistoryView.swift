import SwiftUI

/// Read-only list of today's individual log entries, most recent first.
struct HistoryView: View {

    @ObservedObject var store: HydrationStore

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeStyle = .short
        df.dateStyle = .none
        return df
    }()

    private var sortedEntries: [HydrationLogEntry] {
        store.todayLogEntries.sorted { $0.date > $1.date }
    }

    var body: some View {
        if sortedEntries.isEmpty {
            Text("No logs yet")
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List(sortedEntries) { entry in
                HStack(spacing: 6) {
                    Image(systemName: entry.drinkType.systemImageName)
                        .foregroundColor(.blue)
                        .font(.caption)
                    Text(Self.timeFormatter.string(from: entry.date))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(MLFormatter.formatted(entry.amountML))
                        .fontWeight(.medium)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(MLFormatter.safeInt(entry.amountML)) millilitres of \(entry.drinkType.displayName), logged at \(Self.timeFormatter.string(from: entry.date))")
            }
        }
    }
}

#if DEBUG
struct HistoryView_Previews: PreviewProvider {
    static var previews: some View {
        HistoryView(store: HydrationStore())
    }
}
#endif
