import XCTest

final class HydrationProgressCalculatorTests: XCTestCase {

    // MARK: - dayString(for:)

    func testDayStringProducesExpectedFormat() {
        // Use a fixed date: 2024-03-15 12:00:00 UTC
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        let components = DateComponents(year: 2024, month: 3, day: 15, hour: 12)
        let date = calendar.date(from: components)!

        let result = HydrationProgressCalculator.dayString(for: date)
        // Should match yyyy-MM-dd format
        XCTAssertEqual(result, "2024-03-15")
    }

    func testDayStringForToday() {
        let today = Date()
        let result = HydrationProgressCalculator.dayString(for: today)
        // Verify format: 4 digits, dash, 2 digits, dash, 2 digits
        let regex = #"^\d{4}-\d{2}-\d{2}$"#
        XCTAssertNotNil(result.range(of: regex, options: .regularExpression),
                        "dayString should match yyyy-MM-dd, got: \(result)")
    }

    // MARK: - displayedIntake()

    func testDisplayedIntakeReturnStoredMLWhenDayMatches() {
        let now = Date()
        let today = HydrationProgressCalculator.dayString(for: now)
        let result = HydrationProgressCalculator.displayedIntake(storedML: 750, lastResetDay: today, now: now)
        XCTAssertEqual(result, 750)
    }

    func testDisplayedIntakeReturnsZeroWhenDayDoesNotMatch() {
        let now = Date()
        let result = HydrationProgressCalculator.displayedIntake(storedML: 750, lastResetDay: "2020-01-01", now: now)
        XCTAssertEqual(result, 0)
    }

    func testDisplayedIntakeReturnsZeroForEmptyLastResetDay() {
        let now = Date()
        let result = HydrationProgressCalculator.displayedIntake(storedML: 500, lastResetDay: "", now: now)
        XCTAssertEqual(result, 0)
    }

    func testDisplayedIntakeReturnsZeroAcrossSimulatedDayBoundary() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Singapore")!

        let yesterday = calendar.date(from: DateComponents(year: 2026, month: 7, day: 3, hour: 23))!
        let today = calendar.date(from: DateComponents(year: 2026, month: 7, day: 4, hour: 1))!
        let resetDay = HydrationProgressCalculator.dayString(for: yesterday)

        let result = HydrationProgressCalculator.displayedIntake(storedML: 1250, lastResetDay: resetDay, now: today)
        XCTAssertEqual(result, 0)
    }

    // MARK: - progressFraction()

    func testProgressFractionNormalValues() {
        let result = HydrationProgressCalculator.progressFraction(currentML: 500, goalML: 2000)
        XCTAssertEqual(result, 0.25, accuracy: 0.001)
    }

    func testProgressFractionClampsAtOne() {
        let result = HydrationProgressCalculator.progressFraction(currentML: 2500, goalML: 2000)
        XCTAssertEqual(result, 1.0)
    }

    func testProgressFractionReturnsZeroForZeroGoal() {
        let result = HydrationProgressCalculator.progressFraction(currentML: 500, goalML: 0)
        XCTAssertEqual(result, 0)
    }

    func testProgressFractionReturnsZeroForNegativeGoal() {
        let result = HydrationProgressCalculator.progressFraction(currentML: 500, goalML: -100)
        XCTAssertEqual(result, 0)
    }

    func testProgressFractionZeroCurrent() {
        let result = HydrationProgressCalculator.progressFraction(currentML: 0, goalML: 2000)
        XCTAssertEqual(result, 0)
    }

    func testProgressFractionExactlyAtGoal() {
        let result = HydrationProgressCalculator.progressFraction(currentML: 2000, goalML: 2000)
        XCTAssertEqual(result, 1.0)
    }
}
