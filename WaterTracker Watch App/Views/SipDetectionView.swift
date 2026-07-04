import SwiftUI

/// Self-contained view for the experimental sip-detection feature.
/// Styled consistently with LogEntryView (plain VStack, blue accent, no NavigationStack chrome).
///
/// Integration note: a human will wire this into the app's navigation later.
/// This view expects an `HydrationStore` instance passed in — it calls `store.logIntake(_:)`
/// when the user confirms a detected sip.
struct SipDetectionView: View {

    @ObservedObject var store: HydrationStore
    @StateObject private var detector = SipDetectionService()
    @State private var isEnabled: Bool = false
    @State private var showConfirmation: Bool = false

    var body: some View {
        VStack(spacing: 12) {
            Text("Sip Detection")
                .font(.headline)
                .foregroundColor(.blue)

            Toggle("Experimental", isOn: $isEnabled)
                .tint(.blue)
                .accessibilityLabel("Experimental sip detection, uses wrist motion to suggest logging water")

            Text("May not always detect sips correctly - you'll always be asked to confirm before anything is logged.")
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 8)
        .onAppear {
            isEnabled = SipDetectionService.isEnabled
            if isEnabled {
                detector.startMonitoring()
            }
        }
        .onDisappear {
            detector.stopMonitoring()
        }
        .onChange(of: isEnabled) { newValue in
            SipDetectionService.isEnabled = newValue
            if newValue {
                detector.startMonitoring()
            } else {
                detector.stopMonitoring()
            }
        }
        .onChange(of: detector.possibleSipDetected) { detected in
            if detected {
                showConfirmation = true
            }
        }
        .alert("Possible sip detected", isPresented: $showConfirmation) {
            Button("Log 250 mL") {
                store.logIntake(250)
                detector.acknowledgeDetection()
            }
            Button("Dismiss", role: .cancel) {
                detector.acknowledgeDetection()
            }
        } message: {
            Text("Log 250 mL of water?")
        }
    }
}

#if DEBUG
struct SipDetectionView_Previews: PreviewProvider {
    static var previews: some View {
        SipDetectionView(store: HydrationStore())
    }
}
#endif
