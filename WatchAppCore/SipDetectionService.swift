import CoreMotion
import Combine
import Foundation

/// Experimental "possible sip" detection using wrist-motion heuristics via CoreMotion.
///
/// **Important context on accuracy**: Research on automatic drink detection via wrist
/// accelerometer/gyroscope patterns reports roughly 0.59–0.79 F1 score in real-world
/// (non-lab) conditions — meaningfully unreliable. This service therefore NEVER auto-logs
/// water. It only surfaces a confirmation prompt (`possibleSipDetected`) that the user
/// can accept or dismiss. The user remains in full control of every logged entry.
///
/// **Heuristic (3-phase state machine, NOT ML)**: Uses `SipGestureClassifier` — a pure,
/// framework-free type that validates a full drinking motion sequence (idle → raise → dwell
/// within realistic duration bounds → return) while rejecting common false positives via
/// oscillation detection, pre-raise stillness requirements, and dwell rotation-rate guards.
/// A 30-second cooldown prevents prompt spam from noisy readings.
final class SipDetectionService: ObservableObject {

    // MARK: - Published state (UI reads this)

    @Published private(set) var possibleSipDetected: Bool = false

    // MARK: - UserDefaults opt-in preference

    private static let enabledKey = "com.studises.WaterTracker.sipDetectionEnabled"

    /// Whether the user has opted in to sip detection. Off by default.
    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    // MARK: - Internal state

    private let motionManager = CMMotionManager()

    /// The pure gesture classifier (framework-free, testable with synthetic sequences).
    private var classifier = SipGestureClassifier()

    /// Cooldown between detections to avoid prompt spam (seconds).
    private let cooldownDuration: TimeInterval = 30.0

    /// Timestamp of the last detection, for cooldown enforcement.
    private var lastDetectionTime: Date?

    private var isMonitoring: Bool = false

    // MARK: - Public API

    func startMonitoring() {
        guard !isMonitoring else { return }
        guard motionManager.isDeviceMotionAvailable else {
            // Gracefully do nothing if motion hardware is unavailable (e.g. some Simulator configs).
            return
        }

        isMonitoring = true
        classifier.reset()

        motionManager.deviceMotionUpdateInterval = 0.15 // ~6–7 Hz, balances responsiveness vs battery
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            guard let self = self, self.isMonitoring, let motion = motion, error == nil else { return }
            self.processMotion(motion)
        }
    }

    func stopMonitoring() {
        guard isMonitoring else { return }
        motionManager.stopDeviceMotionUpdates()
        isMonitoring = false
        classifier.reset()
    }

    /// Resets `possibleSipDetected` to false. Call after the user responds to the prompt
    /// (whether they confirmed or dismissed).
    func acknowledgeDetection() {
        possibleSipDetected = false
    }

    // MARK: - Motion processing

    private func processMotion(_ motion: CMDeviceMotion) {
        let pitch = motion.attitude.pitch // radians, positive = wrist tilting up
        let rotMag = sqrt(
            pow(motion.rotationRate.x, 2) +
            pow(motion.rotationRate.y, 2) +
            pow(motion.rotationRate.z, 2)
        )
        let now = Date()

        // Always feed the classifier so its internal phase/stillness/oscillation tracking
        // stays current - a gesture spanning the cooldown boundary must not see stale state
        // once cooldown expires. Only the RESULT is suppressed while on cooldown.
        let confirmed = classifier.processSample(pitch: pitch, rotationRateMagnitude: rotMag, timestamp: now)

        if let last = lastDetectionTime, now.timeIntervalSince(last) < cooldownDuration {
            return
        }

        if confirmed {
            // Full gesture confirmed — surface prompt
            lastDetectionTime = now
            possibleSipDetected = true
        }
    }
}
