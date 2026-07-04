import Foundation

/// Pure, framework-free 3-phase sip gesture classifier.
///
/// Implements a state machine that validates a realistic drinking motion sequence:
/// idle (rest) → dwelling (pitch sustained above threshold within duration bounds,
/// tolerating brief noisy dips below threshold) → confirmed once pitch has genuinely
/// returned to rest.
///
/// Rejection criteria guard against common false positives:
/// - Dwell too short (< minDwellDuration): reflex motions, nose scratching
/// - Dwell too long (> maxDwellDuration): resting arm up, phone at ear
/// - Oscillation guard: multiple confirmed dwell attempts in a preceding window → waving/typing
/// - Pre-raise stillness: no recent period of low rotation-rate before the raise → walking/arm swing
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

    /// How long a confirmed stillness period remains valid as "recent enough" before a raise.
    /// A real raise's own wrist rotation will push rotation-rate above the stillness threshold
    /// before pitch crosses `pitchThreshold` (rotation leads position), so stillness must be
    /// judged against a short grace window ending before the raise motion began — not against
    /// the exact sample where pitch first crosses threshold, which is almost always mid-motion.
    var stillnessGraceWindow: TimeInterval = 2.0

    /// Rotation-rate magnitude threshold below which the wrist is considered "still".
    var stillnessRotationRateThreshold: Double = 0.5

    /// Maximum allowed rotation-rate magnitude during dwell phase.
    /// Excessive rotation during dwell indicates brushing teeth, eating, etc.
    var maxDwellRotationRate: Double = 2.0

    /// Maximum number of confirmed dwell attempts allowed in the oscillation window.
    /// More than this → waving/typing rejection. Only successfully-started dwells count
    /// (not raises rejected for missing stillness), so a walking user whose swing repeatedly
    /// fails the stillness gate never "poisons" this budget for a later, genuinely still sip.
    var maxOscillationTransitions: Int = 2

    /// Time window (seconds) over which oscillation transitions are counted.
    var oscillationWindowDuration: TimeInterval = 5.0

    /// How long pitch must stay below threshold before a dwell is considered genuinely
    /// finished, rather than a brief noisy dip mid-sip (real 6-7Hz sensor data can straddle
    /// a threshold for a sample or two during a sustained hold).
    var returnDebounceDuration: TimeInterval = 0.3

    // MARK: - State

    private enum Phase {
        case idle
        /// `startTime` is the first sample that crossed above threshold (dwell start).
        /// `lastAboveThresholdTime` is the most recent sample that was still above threshold —
        /// used to tolerate brief noisy dips without severing the dwell.
        case dwelling(startTime: Date, lastAboveThresholdTime: Date)
    }

    private var phase: Phase = .idle

    /// Timestamps of confirmed dwell attempts (entries), for oscillation detection.
    private var recentDwellStarts: [Date] = []

    /// Tracks the start of the current continuous stillness run (rotation-rate below threshold).
    /// Reset whenever rotation-rate exceeds the threshold.
    private var stillnessStartTime: Date?

    /// The most recent timestamp at which stillness had already been sustained for
    /// `preRaiseStillnessDuration` — i.e. the last moment we can say "the wrist had recently
    /// been still long enough." Survives short bursts of rotation (like a raise's own motion)
    /// for `stillnessGraceWindow` before expiring.
    private var lastSatisfiedStillnessTime: Date?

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

        updateStillnessTracking(pitch: pitch, rotationRateMagnitude: rotationRateMagnitude, timestamp: timestamp)

        switch phase {
        case .idle:
            guard isAboveThreshold else { return false }

            // Candidate raise detected — validate pre-conditions before accepting.
            guard hasPreRaiseStillness(at: timestamp) else { return false }
            guard !hasExcessiveOscillation(at: timestamp) else { return false }

            // Valid raise — start dwelling from this first above-threshold sample.
            phase = .dwelling(startTime: timestamp, lastAboveThresholdTime: timestamp)
            recordDwellStart(at: timestamp)
            return false

        case .dwelling(let startTime, let lastAboveThresholdTime):
            if isAboveThreshold {
                let dwellDuration = timestamp.timeIntervalSince(startTime)
                if dwellDuration > maxDwellDuration {
                    phase = .idle
                    return false
                }
                if rotationRateMagnitude > maxDwellRotationRate {
                    phase = .idle
                    return false
                }
                phase = .dwelling(startTime: startTime, lastAboveThresholdTime: timestamp)
                return false
            } else {
                // Pitch is below threshold this sample. Tolerate brief noisy dips: only treat
                // this as a genuine return once it's persisted past `returnDebounceDuration`.
                let sinceLastAbove = timestamp.timeIntervalSince(lastAboveThresholdTime)
                if sinceLastAbove < returnDebounceDuration {
                    // Still within debounce — could be noise, stay in dwelling and wait.
                    return false
                }

                // Genuine return. Dwell duration is measured up to the last confirmed
                // above-threshold sample, not this (already-returned) one.
                let dwellDuration = lastAboveThresholdTime.timeIntervalSince(startTime)
                phase = .idle
                return dwellDuration >= minDwellDuration
            }
        }
    }

    /// Resets the classifier to its initial idle state.
    mutating func reset() {
        phase = .idle
        recentDwellStarts = []
        stillnessStartTime = nil
        lastSatisfiedStillnessTime = nil
    }

    // MARK: - Private Helpers

    /// "Stillness" requires both low rotation-rate AND pitch at rest (not already elevated) -
    /// otherwise a too-long dwell that gets rejected (wrist held up, rotation settled) would
    /// look "still" the instant it's rejected and immediately restart a fresh dwell attempt
    /// from the tail end of what was really one continuous over-long hold.
    private mutating func updateStillnessTracking(pitch: Double, rotationRateMagnitude: Double, timestamp: Date) {
        let isStill = rotationRateMagnitude < stillnessRotationRateThreshold && pitch <= pitchThreshold
        if isStill {
            if stillnessStartTime == nil {
                stillnessStartTime = timestamp
            }
            if let start = stillnessStartTime, timestamp.timeIntervalSince(start) >= preRaiseStillnessDuration {
                lastSatisfiedStillnessTime = timestamp
            }
        } else {
            stillnessStartTime = nil
        }
    }

    /// Whether stillness was satisfied recently enough to precede this candidate raise.
    private func hasPreRaiseStillness(at timestamp: Date) -> Bool {
        guard let lastSatisfied = lastSatisfiedStillnessTime else { return false }
        return timestamp.timeIntervalSince(lastSatisfied) <= stillnessGraceWindow
    }

    private mutating func recordDwellStart(at timestamp: Date) {
        recentDwellStarts.append(timestamp)
        let windowStart = timestamp.addingTimeInterval(-oscillationWindowDuration)
        recentDwellStarts.removeAll { $0 < windowStart }
    }

    /// Whether there have been too many dwell attempts in the recent oscillation window.
    private func hasExcessiveOscillation(at timestamp: Date) -> Bool {
        let windowStart = timestamp.addingTimeInterval(-oscillationWindowDuration)
        let recentCount = recentDwellStarts.filter { $0 >= windowStart }.count
        return recentCount >= maxOscillationTransitions
    }
}
