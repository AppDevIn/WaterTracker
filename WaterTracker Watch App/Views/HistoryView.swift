import SwiftUI

/// Today's individual log entries with swipe-to-delete and tap-to-edit.
struct HistoryView: View {

    @ObservedObject var store: HydrationStore

    @State private var editingEntry: HydrationLogEntry?
    @State private var showEditSheet = false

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
                Button {
                    editingEntry = entry
                    showEditSheet = true
                } label: {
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
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(MLFormatter.safeInt(entry.amountML)) millilitres of \(entry.drinkType.displayName), logged at \(Self.timeFormatter.string(from: entry.date))")
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        store.deleteLoggedEntry(entry)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
            .sheet(isPresented: $showEditSheet) {
                if let entry = editingEntry {
                    EditHistoryEntryView(store: store, entry: entry, isPresented: $showEditSheet)
                }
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
