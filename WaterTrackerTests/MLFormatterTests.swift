import XCTest

final class MLFormatterTests: XCTestCase {

    // MARK: - safeInt()

    func testSafeIntNormalValues() {
        XCTAssertEqual(MLFormatter.safeInt(750), 750)
        XCTAssertEqual(MLFormatter.safeInt(100), 100)
        XCTAssertEqual(MLFormatter.safeInt(2000), 2000)
    }

    func testSafeIntZero() {
        XCTAssertEqual(MLFormatter.safeInt(0), 0)
    }

    func testSafeIntRoundsCorrectly() {
        // 749.6 rounds to 750
        XCTAssertEqual(MLFormatter.safeInt(749.6), 750)
        // 749.4 rounds to 749
        XCTAssertEqual(MLFormatter.safeInt(749.4), 749)
        // Swift's Double.rounded() uses .toNearestOrAwayFromZero
        // 0.5 rounds to 1
        XCTAssertEqual(MLFormatter.safeInt(0.5), 1)
        // 1.5 rounds to 2
        XCTAssertEqual(MLFormatter.safeInt(1.5), 2)
    }

    func testSafeIntNaN() {
        XCTAssertEqual(MLFormatter.safeInt(Double.nan), 0)
    }

    func testSafeIntInfinity() {
        XCTAssertEqual(MLFormatter.safeInt(Double.infinity), 0)
        XCTAssertEqual(MLFormatter.safeInt(-Double.infinity), 0)
    }

    // MARK: - formatted()

    func testFormattedNormalValues() {
        XCTAssertEqual(MLFormatter.formatted(750), "750 mL")
        XCTAssertEqual(MLFormatter.formatted(2000), "2000 mL")
    }

    func testFormattedZero() {
        XCTAssertEqual(MLFormatter.formatted(0), "0 mL")
    }

    func testFormattedRoundsBeforeFormatting() {
        XCTAssertEqual(MLFormatter.formatted(749.6), "750 mL")
        XCTAssertEqual(MLFormatter.formatted(749.4), "749 mL")
    }

    func testFormattedNaN() {
        XCTAssertEqual(MLFormatter.formatted(Double.nan), "0 mL")
    }

    func testFormattedInfinity() {
        XCTAssertEqual(MLFormatter.formatted(Double.infinity), "0 mL")
        XCTAssertEqual(MLFormatter.formatted(-Double.infinity), "0 mL")
    }
}
