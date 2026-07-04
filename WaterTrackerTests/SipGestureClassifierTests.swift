import XCTest

/// Unit tests for `SipGestureClassifier` — the pure, framework-free 3-phase sip gesture
/// state machine. Each test feeds synthetic sample sequences (arrays of pitch, rotation-rate
/// magnitude, and timestamp values) to verify that valid sips are confirmed and various
/// false-positive scenarios are correctly rejected.
///
/// No CoreMotion dependency — these tests run in any environment (Simulator or CI).
final class SipGestureClassifierTests: XCTestCase {

    private var classifier = SipGestureClassifier()

    override func setUp() {
        super.setUp()
        classifier = SipGestureClassifier()
    }

    // MARK: - Helpers

    /// Creates a Date offset from a reference point by the given seconds.
    private func time(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: seconds)
    }

    /// Feeds a sequence of samples and returns whether any returned true (confirmed sip).
    /// Each tuple: (pitch, rotationRateMagnitude, secondsFromStart)
    @discardableResult
    private func feedSamples(_ samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)]) -> Bool {
        var confirmed = false
        for sample in samples {
            if classifier.processSample(
                pitch: sample.pitch,
                rotationRateMagnitude: sample.rotRate,
                timestamp: time(sample.seconds)
            ) {
                confirmed = true
            }
        }
        return confirmed
    }

    /// Returns which sample index triggered confirmation (nil if none did).
    private func confirmationIndex(_ samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)]) -> Int? {
        for (index, sample) in samples.enumerated() {
            if classifier.processSample(
                pitch: sample.pitch,
                rotationRateMagnitude: sample.rotRate,
                timestamp: time(sample.seconds)
            ) {
                return index
            }
        }
        return nil
    }

    // MARK: - Valid Sip Sequence

    /// A clean, realistic sip: stillness at rest → smooth raise → dwell 1.5s → smooth return.
    /// Should confirm exactly once on the return sample.
    func testValidSipSequenceConfirms() {
        // Phase 1: Idle/stillness — low rotation rate, pitch at rest for 1 second
        // (samples at 0.15s intervals to simulate ~6.7 Hz update rate)
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []

        // 1s of stillness (7 samples at 0.15s intervals), pitch near 0, low rotation
        for i in 0..<7 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: Double(i) * 0.15))
        }

        // Phase 2: Raise — pitch crosses threshold (0.8 rad)
        // Sample at t=1.05s: pitch jumps above threshold
        samples.append((pitch: 0.9, rotRate: 0.3, seconds: 1.05))

        // Phase 3: Dwell — pitch stays above threshold for ~1.5s (10 samples)
        for i in 0..<10 {
            samples.append((pitch: 0.95, rotRate: 0.2, seconds: 1.20 + Double(i) * 0.15))
        }

        // Phase 4: Return — pitch drops below threshold. Two consecutive below-threshold
        // samples are required (returnDebounceDuration) so a single noisy dip mid-sip can't
        // be mistaken for the real return - confirmation lands on the second one.
        samples.append((pitch: 0.3, rotRate: 0.3, seconds: 2.70))
        samples.append((pitch: 0.2, rotRate: 0.2, seconds: 3.10)) // clear margin past the 0.3s debounce

        let index = confirmationIndex(samples)
        XCTAssertNotNil(index, "Valid sip sequence should confirm")
        // Should confirm on the last sample (second below-threshold sample, past debounce)
        XCTAssertEqual(index, samples.count - 1)
    }

    /// Confirms that the return value is true exactly ONCE — subsequent samples don't re-trigger.
    func testValidSipConfirmsExactlyOnce() {
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []

        // Stillness
        for i in 0..<7 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: Double(i) * 0.15))
        }
        // Raise
        samples.append((pitch: 0.9, rotRate: 0.3, seconds: 1.05))
        // Dwell (1.5s)
        for i in 0..<10 {
            samples.append((pitch: 0.95, rotRate: 0.2, seconds: 1.20 + Double(i) * 0.15))
        }
        // Return
        samples.append((pitch: 0.3, rotRate: 0.3, seconds: 2.70))
        // Additional rest samples after the return
        samples.append((pitch: 0.2, rotRate: 0.1, seconds: 2.85))
        samples.append((pitch: 0.1, rotRate: 0.1, seconds: 3.00))

        var confirmCount = 0
        for sample in samples {
            if classifier.processSample(
                pitch: sample.pitch,
                rotationRateMagnitude: sample.rotRate,
                timestamp: time(sample.seconds)
            ) {
                confirmCount += 1
            }
        }
        XCTAssertEqual(confirmCount, 1, "Should confirm exactly once per complete gesture")
    }

    // MARK: - Too-Short Dwell (Reflex Motion / Nose Scratch)

    /// Dwell of only 0.3s (< 0.8s minimum) — simulates a quick reflex motion.
    func testTooShortDwellRejects() {
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []

        // Stillness
        for i in 0..<7 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: Double(i) * 0.15))
        }
        // Raise
        samples.append((pitch: 0.9, rotRate: 0.3, seconds: 1.05))
        // Very brief dwell — only 2 samples (~0.3s)
        samples.append((pitch: 0.9, rotRate: 0.2, seconds: 1.20))
        samples.append((pitch: 0.85, rotRate: 0.2, seconds: 1.35))
        // Return too quickly (only ~0.3s of dwell). Two below-threshold samples so the
        // return genuinely resolves past the debounce - this must be rejected because the
        // dwell itself was too short, not merely because debounce never completed.
        samples.append((pitch: 0.3, rotRate: 0.3, seconds: 1.50))
        samples.append((pitch: 0.2, rotRate: 0.2, seconds: 1.90)) // clear margin past the 0.3s debounce

        let confirmed = feedSamples(samples)
        XCTAssertFalse(confirmed, "Too-short dwell (reflex motion) should be rejected")
    }

    // MARK: - Too-Long Dwell (Resting Arm Up)

    /// Dwell exceeds 4.0s maximum — simulates resting arm up or holding phone at ear.
    func testTooLongDwellRejects() {
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []

        // Stillness
        for i in 0..<7 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: Double(i) * 0.15))
        }
        // Raise
        samples.append((pitch: 0.9, rotRate: 0.3, seconds: 1.05))
        // Long dwell — 30 samples over 4.5s (exceeds 4.0s max)
        for i in 0..<30 {
            samples.append((pitch: 0.9, rotRate: 0.2, seconds: 1.20 + Double(i) * 0.15))
        }
        // Return after the long dwell
        samples.append((pitch: 0.3, rotRate: 0.3, seconds: 5.70))

        let confirmed = feedSamples(samples)
        XCTAssertFalse(confirmed, "Too-long dwell (resting arm up) should be rejected")
    }

    // MARK: - Oscillation / Waving / Typing

    /// Multiple rapid raise/lower cycles simulating waving or typing — oscillation guard rejects.
    func testOscillationWavingRejects() {
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []
        var t: TimeInterval = 0

        // Initial stillness
        for _ in 0..<5 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: t))
            t += 0.15
        }

        // Rapid oscillation: 4 quick raise/lower cycles within 3 seconds
        // This simulates waving or typing (> 2 transitions in 5s window)
        for _ in 0..<4 {
            // Rise above threshold briefly
            samples.append((pitch: 0.9, rotRate: 0.4, seconds: t))
            t += 0.3
            // Drop below
            samples.append((pitch: 0.2, rotRate: 0.4, seconds: t))
            t += 0.3
        }

        // Now try a "real" sip after the oscillation — should still be rejected
        // because the oscillation window still contains the recent transitions
        // Add some brief stillness
        for _ in 0..<4 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: t))
            t += 0.15
        }
        // Attempt raise
        samples.append((pitch: 0.9, rotRate: 0.3, seconds: t))
        t += 0.15
        // Dwell
        for _ in 0..<10 {
            samples.append((pitch: 0.9, rotRate: 0.2, seconds: t))
            t += 0.15
        }
        // Return
        samples.append((pitch: 0.3, rotRate: 0.3, seconds: t))

        let confirmed = feedSamples(samples)
        XCTAssertFalse(confirmed, "Oscillation (waving/typing) should be rejected by oscillation guard")
    }

    // MARK: - No Pre-Raise Stillness (Walking / Arm Swing)

    /// Raise attempt with high rotation-rate continuously through the raise and dwell —
    /// simulates walking/arm-swinging with an incidental pitch elevation (arm swing upward).
    /// The key: rotation-rate stays high throughout, so stillness is never established.
    func testNoPreRaiseStillnessRejects() {
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []

        // High rotation rate (walking/arm swinging) — no stillness period
        for i in 0..<7 {
            samples.append((pitch: 0.2, rotRate: 1.5, seconds: Double(i) * 0.15))
        }
        // Attempt raise — rotation rate still high (arm swing carries the wrist upward)
        samples.append((pitch: 0.9, rotRate: 1.2, seconds: 1.05))
        // Pitch stays high but rotation rate also stays high (still walking, not a deliberate sip)
        for i in 0..<10 {
            samples.append((pitch: 0.9, rotRate: 1.0, seconds: 1.20 + Double(i) * 0.15))
        }
        // Return
        samples.append((pitch: 0.3, rotRate: 1.2, seconds: 2.70))

        let confirmed = feedSamples(samples)
        XCTAssertFalse(confirmed, "Raise without pre-raise stillness (walking) should be rejected")
    }

    // MARK: - High Dwell Rotation Rate (Brushing Teeth)

    /// Pitch stays above threshold but with high rotation-rate during dwell — brushing teeth.
    func testHighDwellRotationRateRejects() {
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []

        // Stillness
        for i in 0..<7 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: Double(i) * 0.15))
        }
        // Raise
        samples.append((pitch: 0.9, rotRate: 0.3, seconds: 1.05))
        // Dwell with HIGH rotation rate (simulating brushing teeth — oscillating while arm is up)
        for i in 0..<10 {
            samples.append((pitch: 0.9, rotRate: 3.0, seconds: 1.20 + Double(i) * 0.15))
        }
        // Return
        samples.append((pitch: 0.3, rotRate: 0.3, seconds: 2.70))

        let confirmed = feedSamples(samples)
        XCTAssertFalse(confirmed, "High rotation rate during dwell (brushing teeth) should be rejected")
    }

    // MARK: - Pitch Stays Up Forever (Never Returns)

    /// Pitch rises and stays above threshold indefinitely without returning — should timeout-reject.
    func testPitchStaysUpForeverRejects() {
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []

        // Stillness
        for i in 0..<7 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: Double(i) * 0.15))
        }
        // Raise
        samples.append((pitch: 0.9, rotRate: 0.3, seconds: 1.05))
        // Stays up for 6 seconds (well beyond 4.0s max dwell) — never returns
        for i in 0..<40 {
            samples.append((pitch: 0.9, rotRate: 0.2, seconds: 1.20 + Double(i) * 0.15))
        }

        let confirmed = feedSamples(samples)
        XCTAssertFalse(confirmed, "Pitch that stays up forever should be rejected by max dwell timeout")
    }

    // MARK: - Multiple Valid Sips in Sequence

    /// Two valid sips separated by sufficient rest — both should confirm independently.
    func testMultipleValidSipsConfirmIndependently() {
        var confirmCount = 0

        // --- First sip ---
        // Stillness
        for i in 0..<7 {
            if classifier.processSample(pitch: 0.1, rotationRateMagnitude: 0.1, timestamp: time(Double(i) * 0.15)) {
                confirmCount += 1
            }
        }
        // Raise
        if classifier.processSample(pitch: 0.9, rotationRateMagnitude: 0.3, timestamp: time(1.05)) {
            confirmCount += 1
        }
        // Dwell (1.5s)
        for i in 0..<10 {
            if classifier.processSample(pitch: 0.95, rotationRateMagnitude: 0.2, timestamp: time(1.20 + Double(i) * 0.15)) {
                confirmCount += 1
            }
        }
        // Return (two samples with clear margin past the 0.3s debounce)
        if classifier.processSample(pitch: 0.3, rotationRateMagnitude: 0.3, timestamp: time(2.70)) {
            confirmCount += 1
        }
        if classifier.processSample(pitch: 0.2, rotationRateMagnitude: 0.2, timestamp: time(3.10)) {
            confirmCount += 1
        }

        XCTAssertEqual(confirmCount, 1, "First sip should confirm")

        // --- Inter-sip rest (enough time to clear oscillation window and build stillness) ---
        let secondSipBase: TimeInterval = 10.0
        for i in 0..<7 {
            if classifier.processSample(pitch: 0.1, rotationRateMagnitude: 0.1, timestamp: time(secondSipBase + Double(i) * 0.15)) {
                confirmCount += 1
            }
        }

        // --- Second sip ---
        // Raise
        if classifier.processSample(pitch: 0.9, rotationRateMagnitude: 0.3, timestamp: time(secondSipBase + 1.05)) {
            confirmCount += 1
        }
        // Dwell (1.5s)
        for i in 0..<10 {
            if classifier.processSample(pitch: 0.95, rotationRateMagnitude: 0.2, timestamp: time(secondSipBase + 1.20 + Double(i) * 0.15)) {
                confirmCount += 1
            }
        }
        // Return (two samples with clear margin past the 0.3s debounce)
        if classifier.processSample(pitch: 0.3, rotationRateMagnitude: 0.3, timestamp: time(secondSipBase + 2.70)) {
            confirmCount += 1
        }
        if classifier.processSample(pitch: 0.2, rotationRateMagnitude: 0.2, timestamp: time(secondSipBase + 3.10)) {
            confirmCount += 1
        }

        XCTAssertEqual(confirmCount, 2, "Both sips should confirm independently")
    }

    // MARK: - Reset

    /// Calling reset() mid-gesture should abort the current gesture.
    func testResetAbortsCurrentGesture() {
        // Start a valid sip
        for i in 0..<7 {
            _ = classifier.processSample(pitch: 0.1, rotationRateMagnitude: 0.1, timestamp: time(Double(i) * 0.15))
        }
        _ = classifier.processSample(pitch: 0.9, rotationRateMagnitude: 0.3, timestamp: time(1.05))
        _ = classifier.processSample(pitch: 0.9, rotationRateMagnitude: 0.2, timestamp: time(1.20))

        // Reset mid-dwell
        classifier.reset()

        // Continue what would have been a valid dwell + return — should NOT confirm
        // because reset put us back in idle without stillness history
        for i in 0..<8 {
            _ = classifier.processSample(pitch: 0.9, rotationRateMagnitude: 0.2, timestamp: time(1.35 + Double(i) * 0.15))
        }
        let result = classifier.processSample(pitch: 0.3, rotationRateMagnitude: 0.3, timestamp: time(2.55))
        XCTAssertFalse(result, "Reset should abort the in-progress gesture")
    }

    // MARK: - Edge: Exactly-at-threshold pitch doesn't trigger

    /// Pitch exactly at threshold (not above) should not enter raise phase.
    func testExactThresholdDoesNotTrigger() {
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []

        // Stillness
        for i in 0..<7 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: Double(i) * 0.15))
        }
        // Pitch exactly at threshold (0.8) — should NOT cross (> not >=)
        samples.append((pitch: 0.8, rotRate: 0.3, seconds: 1.05))
        for i in 0..<10 {
            samples.append((pitch: 0.8, rotRate: 0.2, seconds: 1.20 + Double(i) * 0.15))
        }
        samples.append((pitch: 0.3, rotRate: 0.3, seconds: 2.70))

        let confirmed = feedSamples(samples)
        XCTAssertFalse(confirmed, "Pitch exactly at threshold (not above) should not trigger")
    }

    // MARK: - Realistic Sensor Noise

    /// A real raise's own wrist rotation naturally pushes rotation-rate above the stillness
    /// threshold BEFORE pitch crosses the pitch threshold (rotation leads position) - so the
    /// exact sample where pitch first crosses 0.8 rad is almost always mid-motion, not still.
    /// Stillness must be judged against a recent grace window, not the crossing sample itself.
    func testRaiseWithElevatedRotationDuringLiftStillConfirms() {
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []

        // Genuine rest: low rotation, low pitch, long enough to satisfy preRaiseStillnessDuration.
        for i in 0..<7 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: Double(i) * 0.15))
        }
        // The lift itself: rotation-rate spikes well above the 0.5 stillness threshold as the
        // wrist accelerates upward, pitch climbing but not yet past 0.8.
        samples.append((pitch: 0.4, rotRate: 0.9, seconds: 1.05))
        samples.append((pitch: 0.65, rotRate: 0.9, seconds: 1.20))
        // Pitch crosses threshold on this sample - rotation is STILL elevated from the lift,
        // not still. Without the grace-window fix this would be incorrectly rejected.
        samples.append((pitch: 0.9, rotRate: 0.7, seconds: 1.35))
        // Dwell settles once the cup is at the mouth
        for i in 0..<10 {
            samples.append((pitch: 0.95, rotRate: 0.2, seconds: 1.50 + Double(i) * 0.15))
        }
        // Return (two samples with clear margin past the 0.3s debounce)
        samples.append((pitch: 0.3, rotRate: 0.3, seconds: 3.00))
        samples.append((pitch: 0.2, rotRate: 0.2, seconds: 3.40))

        let confirmed = feedSamples(samples)
        XCTAssertTrue(confirmed, "A real sip's own lift motion must not cause a false rejection via the stillness check")
    }

    /// Pitch hovering right at the noisy edge of the threshold during dwell (real ~6-7Hz sensor
    /// data can straddle a boundary for a sample or two) should not sever a genuine dwell.
    func testNoisyThresholdDipMidDwellStillConfirms() {
        var samples: [(pitch: Double, rotRate: Double, seconds: TimeInterval)] = []

        for i in 0..<7 {
            samples.append((pitch: 0.1, rotRate: 0.1, seconds: Double(i) * 0.15))
        }
        samples.append((pitch: 0.9, rotRate: 0.3, seconds: 1.05))
        // Dwell with a single noisy dip just below threshold in the middle (sensor jitter),
        // immediately followed by pitch back above threshold - should be tolerated as noise.
        samples.append((pitch: 0.95, rotRate: 0.2, seconds: 1.20))
        samples.append((pitch: 0.95, rotRate: 0.2, seconds: 1.35))
        samples.append((pitch: 0.78, rotRate: 0.2, seconds: 1.50)) // noisy dip below threshold
        samples.append((pitch: 0.95, rotRate: 0.2, seconds: 1.65)) // back above - noise, not a return
        for i in 0..<6 {
            samples.append((pitch: 0.95, rotRate: 0.2, seconds: 1.80 + Double(i) * 0.15))
        }
        // Genuine return (two samples with clear margin past the 0.3s debounce)
        samples.append((pitch: 0.3, rotRate: 0.3, seconds: 2.85))
        samples.append((pitch: 0.2, rotRate: 0.2, seconds: 3.25))

        let confirmed = feedSamples(samples)
        XCTAssertTrue(confirmed, "A single noisy sample dipping below threshold mid-dwell should not sever a genuine sip")
    }
}
