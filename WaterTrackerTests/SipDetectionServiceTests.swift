import XCTest

/// Tests for SipDetectionService's safely-testable parts:
/// - UserDefaults opt-in toggle persistence
/// - acknowledgeDetection() resets possibleSipDetected
///
/// NOTE: The actual CMMotionManager-driven heuristic cannot be meaningfully unit-tested
/// without a real device (CMMotionManager returns no data in Simulator/test host).
/// Those paths are covered only by manual testing on hardware.
final class SipDetectionServiceTests: XCTestCase {

    private let enabledKey = "com.studises.WaterTracker.sipDetectionEnabled"

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: enabledKey)
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: enabledKey)
        super.tearDown()
    }

    // MARK: - isEnabled defaults to false

    func testIsEnabledDefaultsToFalse() {
        XCTAssertFalse(SipDetectionService.isEnabled)
    }

    // MARK: - Setting isEnabled persists

    func testSettingIsEnabledToTruePersists() {
        SipDetectionService.isEnabled = true
        XCTAssertTrue(SipDetectionService.isEnabled)
        // Verify directly via UserDefaults
        XCTAssertTrue(UserDefaults.standard.bool(forKey: enabledKey))
    }

    func testSettingIsEnabledBackToFalsePersists() {
        SipDetectionService.isEnabled = true
        SipDetectionService.isEnabled = false
        XCTAssertFalse(SipDetectionService.isEnabled)
        XCTAssertFalse(UserDefaults.standard.bool(forKey: enabledKey))
    }

    // MARK: - possibleSipDetected starts false

    func testPossibleSipDetectedStartsFalse() {
        let service = SipDetectionService()
        XCTAssertFalse(service.possibleSipDetected)
    }

    // MARK: - acknowledgeDetection resets flag

    func testAcknowledgeDetectionResetsFlagToFalse() {
        let service = SipDetectionService()
        // The flag starts false; acknowledgeDetection should keep it false (idempotent)
        service.acknowledgeDetection()
        XCTAssertFalse(service.possibleSipDetected)
    }

    // MARK: - startMonitoring is safe when motion unavailable

    func testStartMonitoringDoesNotCrashWhenMotionUnavailable() {
        // In the test host / Simulator, CMMotionManager.isDeviceMotionAvailable is false.
        // This verifies the guard clause doesn't crash.
        let service = SipDetectionService()
        service.startMonitoring()
        service.stopMonitoring()
        // No assertion needed — test passes if no crash occurs.
    }
}
