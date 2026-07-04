import SwiftUI
import WatchKit

/// Five-page swipeable layout: Home (water wave), Log (crown dial), History (today's entries),
/// Settings (manual goal override), Sip Detection (experimental, opt-in).
struct MainTrackingView: View {

    @EnvironmentObject var store: HydrationStore

    @State private var selectedPage = 0

    var body: some View {
        TabView(selection: $selectedPage) {
            // Page 0: Home – glanceable animated water visualization
            WaterWaveView(
                progress: HydrationProgressCalculator.progressFraction(
                    currentML: store.todayTotalML,
                    goalML: store.cachedGoalML
                ),
                currentML: store.todayTotalML,
                goalML: store.cachedGoalML,
                showCelebration: store.justReachedGoalToday,
                paceStatusText: ReminderScheduling.paceStatusDescription(
                    currentML: store.todayTotalML,
                    goalML: store.cachedGoalML,
                    now: Date()
                ),
                isBehindPace: ReminderScheduling.isBehindPace(
                    currentML: store.todayTotalML,
                    now: Date(),
                    goalML: store.cachedGoalML
                )
            )
            .tag(0)

            // Page 1: Log – Digital Crown dial entry
            LogEntryView(store: store) {
                selectedPage = 0
            }
            .tag(1)

            // Page 2: History – today's log entries
            HistoryView(store: store)
                .tag(2)

            // Page 3: Settings – manual goal adjustment
            SettingsView(store: store)
                .tag(3)

            // Page 4: Sip Detection – experimental opt-in motion-based logging
            SipDetectionView(store: store)
                .tag(4)
        }
        .tabViewStyle(.page)
        .task {
            store.resetIfNewDay()
            await NotificationScheduler.shared.refreshForCurrentProgress(
                currentML: store.todayTotalML,
                goal: store.cachedGoalML,
                lastLogDate: store.lastLogDate
            )
        }
        .task(id: store.justReachedGoalToday) {
            guard store.justReachedGoalToday else { return }
            // Play success haptic once when celebration triggers
            WKInterfaceDevice.current().play(.success)
            // Auto-clear after the sparkle animation finishes (3 repeats x 0.7s x
            // autoreverse ~= 4.2s) so it isn't cut off mid-fade.
            //
            // Deliberately NOT `try?`: if this task is cancelled (superseded by a new
            // celebration before this one's sleep finished), Task.sleep throws and we
            // must NOT call acknowledgeCelebration() - otherwise a stale, cancelled task
            // could clear the *new* celebration's flag out from under it.
            do {
                try await Task.sleep(nanoseconds: 4_300_000_000)
                store.acknowledgeCelebration()
            } catch {
                // Cancelled by a newer celebration - let that task own the clear.
            }
        }
    }
}

#if DEBUG
struct MainTrackingView_Previews: PreviewProvider {
    static var previews: some View {
        MainTrackingView()
            .environmentObject(HydrationStore())
    }
}
#endif
