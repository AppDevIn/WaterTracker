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
/// **Heuristic (simple threshold-based, NOT ML)**: Detects a wrist-raise-then-tilt pattern
/// by monitoring `CMDeviceMotion.attitude.pitch`. When pitch exceeds a threshold (~0.8 rad)
/// sustained for ~1.5 seconds (indicating the wrist tilting up as if raising a cup to the
/// mouth), followed by a return below the threshold, `possibleSipDetected` is set to true.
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

    /// Pitch threshold in radians — wrist tilted upward (raising a cup to the mouth).
    private let pitchThreshold: Double = 0.8

    /// How long the pitch must stay above threshold to count as a sip gesture (seconds).
    private let sustainedDuration: TimeInterval = 1.5

    /// Cooldown between detections to avoid prompt spam (seconds).
    private let cooldownDuration: TimeInterval = 30.0

    /// Timestamp when pitch first exceeded the threshold during the current candidate gesture.
    private var tiltStartTime: Date?

    /// Whether we're currently in the "pitch above threshold" phase.
    private var isTilted: Bool = false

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
        tiltStartTime = nil
        isTilted = false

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
        tiltStartTime = nil
        isTilted = false
    }

    /// Resets `possibleSipDetected` to false. Call after the user responds to the prompt
    /// (whether they confirmed or dismissed).
    func acknowledgeDetection() {
        possibleSipDetected = false
    }

    // MARK: - Heuristic logic

    private func processMotion(_ motion: CMDeviceMotion) {
        let pitch = motion.attitude.pitch // radians, positive = wrist tilting up
        let now = Date()

        // Enforce cooldown
        if let last = lastDetectionTime, now.timeIntervalSince(last) < cooldownDuration {
            return
        }

        if pitch > pitchThreshold {
            if !isTilted {
                // Start tracking a potential sip gesture
                isTilted = true
                tiltStartTime = now
            }
            // Still tilted — check if sustained long enough (we'll confirm on return)
        } else {
            // Pitch dropped below threshold
            if isTilted, let start = tiltStartTime {
                let duration = now.timeIntervalSince(start)
                if duration >= sustainedDuration {
                    // Pattern complete: tilt sustained then returned — possible sip
                    lastDetectionTime = now
                    possibleSipDetected = true
                }
            }
            // Reset tilt tracking
            isTilted = false
            tiltStartTime = nil
        }
    }
}
