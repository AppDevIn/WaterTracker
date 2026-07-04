import Foundation

/// Pure, framework-free 3-phase sip gesture classifier.
///
/// Implements a state machine that validates a realistic drinking motion sequence:
/// idle (rest) → raising (pitch crosses threshold) → dwelling (pitch sustained above
/// threshold within duration bounds) → returning (pitch drops back below threshold) → confirmed.
///
/// Rejection criteria guard against common false positives:
/// - Dwell too short (< minDwellDuration): reflex motions, nose scratching
/// - Dwell too long (> maxDwellDuration): resting arm up, phone at ear
/// - Oscillation guard: multiple raise/lower transitions in preceding window → waving/typing
/// - Pre-raise stillness: insufficient low rotation-rate period before raise → walking/arm swing
/// - Dwell rotation-rate: excessive gyroscope activity during dwell → brushing teeth, eating
///
/// This type has NO CoreMotion dependency — it operates on plain Double/Date inputs and
/// is fully unit-testable with synthetic sample sequences.
struct SipGestureClassifier {

    // MARK: - Configuration

    /// Pitch threshold in radians — wrist tilted upward (raising a cup to mouth).
    var pitchThreshold: Double = 0.8

    /// Minimum dwell duration (seconds). Below this → reflex/noise rejection.
    var minDwellDuration: TimeInterval = 0.8

    /// Maximum dwell duration (seconds). Above this → non-sip hold rejection.
    var maxDwellDuration: TimeInterval = 4.0

    /// Minimum stillness duration (seconds) of low rotation-rate required before a raise
    /// is considered valid. Filters out walking/arm-swing where there's no rest period.
    var preRaiseStillnessDuration: TimeInterval = 0.5

    /// Rotation-rate magnitude threshold below which the wrist is considered "still".
    var stillnessRotationRateThreshold: Double = 0.5

    /// Maximum allowed rotation-rate magnitude during dwell phase.
    /// Excessive rotation during dwell indicates brushing teeth, eating, etc.
    var maxDwellRotationRate: Double = 2.0

    /// Maximum number of raise/lower transitions allowed in the oscillation window.
    /// More than this → waving/typing rejection.
    var maxOscillationTransitions: Int = 2

    /// Time window (seconds) over which oscillation transitions are counted.
    var oscillationWindowDuration: TimeInterval = 5.0

    // MARK: - State

    private enum Phase {
        case idle
        case raising
        case dwelling(startTime: Date)
    }

    private var phase: Phase = .idle

    /// Timestamps of pitch threshold crossings (both up and down) for oscillation detection.
    private var recentTransitions: [Date] = []

    /// Tracks the most recent continuous stillness start time.
    /// Reset whenever rotation-rate exceeds the stillness threshold.
    private var stillnessStartTime: Date?

    /// Whether pitch was above threshold on the previous sample (for transition tracking).
    private var wasAboveThreshold: Bool = false

    // MARK: - Public API

    /// Processes a single motion sample. Returns `true` exactly once when a full valid
    /// gesture sequence completes — `false` otherwise.
    ///
    /// - Parameters:
    ///   - pitch: Attitude pitch in radians (positive = wrist tilting up).
    ///   - rotationRateMagnitude: Magnitude of the rotation rate vector (rad/s).
    ///   - timestamp: The time of this sample.
    /// - Returns: `true` if a confirmed sip gesture completed on this sample.
    mutating func processSample(pitch: Double, rotationRateMagnitude: Double, timestamp: Date) -> Bool {
        let isAboveThreshold = pitch > pitchThreshold

        // Track transitions for oscillation detection
        if isAboveThreshold != wasAboveThreshold {
            recentTransitions.append(timestamp)
            // Prune old transitions outside the window
            let windowStart = timestamp.addingTimeInterval(-oscillationWindowDuration)
            recentTransitions.removeAll { $0 < windowStart }
        }
        wasAboveThreshold = isAboveThreshold

        // Track stillness (low rotation-rate periods)
        if rotationRateMagnitude < stillnessRotationRateThreshold {
            if stillnessStartTime == nil {
                stillnessStartTime = timestamp
            }
        } else {
            stillnessStartTime = nil
        }

        switch phase {
        case .idle:
            if isAboveThreshold {
                // Candidate raise detected — validate pre-conditions before accepting
                if !hasPreRaiseStillness(at: timestamp) {
                    // No stillness before raise → reject, stay idle
                    // (wasAboveThreshold is already set, so next below-threshold will record transition)
                    return false
                }
                if hasExcessiveOscillation(at: timestamp) {
                    // Too many recent transitions → waving/typing, reject
                    return false
                }
                // Valid raise — enter raising phase
                phase = .raising
            }
            return false

        case .raising:
            if isAboveThreshold {
                // Pitch still above threshold — transition to dwelling
                phase = .dwelling(startTime: timestamp)
            } else {
                // Pitch dropped back before establishing dwell — too brief, reset
                phase = .idle
            }
            return false

        case .dwelling(let startTime):
            if isAboveThreshold {
                // Still dwelling — check if dwell has exceeded maximum
                let dwellDuration = timestamp.timeIntervalSince(startTime)
                if dwellDuration > maxDwellDuration {
                    // Too long — non-sip hold, reject
                    phase = .idle
                    return false
                }
                // Check for excessive rotation during dwell (brushing teeth, etc.)
                if rotationRateMagnitude > maxDwellRotationRate {
                    // High gyro activity during dwell → reject
                    phase = .idle
                    return false
                }
                return false
            } else {
                // Pitch dropped below threshold — returning phase
                let dwellDuration = timestamp.timeIntervalSince(startTime)
                if dwellDuration < minDwellDuration {
                    // Too short — reflex/noise, reject
                    phase = .idle
                    return false
                }
                // Full valid sequence completed: idle → raise → dwell (within bounds) → return
                phase = .idle
                return true
            }
        }
    }

    /// Resets the classifier to its initial idle state.
    mutating func reset() {
        phase = .idle
        recentTransitions = []
        stillnessStartTime = nil
        wasAboveThreshold = false
    }

    // MARK: - Private Helpers

    /// Whether there was sufficient low-rotation-rate stillness immediately before `timestamp`.
    private func hasPreRaiseStillness(at timestamp: Date) -> Bool {
        guard let start = stillnessStartTime else { return false }
        let stillnessDuration = timestamp.timeIntervalSince(start)
        return stillnessDuration >= preRaiseStillnessDuration
    }

    /// Whether there are too many raise/lower transitions in the recent oscillation window.
    private func hasExcessiveOscillation(at timestamp: Date) -> Bool {
        let windowStart = timestamp.addingTimeInterval(-oscillationWindowDuration)
        let recentCount = recentTransitions.filter { $0 >= windowStart }.count
        // The current transition is already appended, so we compare against the threshold.
        // "More than maxOscillationTransitions" means the current raise is part of a flurry.
        return recentCount > maxOscillationTransitions
    }
}
