import XCTest

final class HydrationProgressCalculatorComplicationTests: XCTestCase {
    func testDisplayedIntakeReturnsStoredAmountWhenLastResetDayMatchesToday() {
        let now = date(year: 2026, month: 7, day: 4, hour: 10)
        let resetDay = HydrationProgressCalculator.dayString(for: now)

        let displayed = HydrationProgressCalculator.displayedIntake(
            storedML: 1250,
            lastResetDay: resetDay,
            now: now
        )

        XCTAssertEqual(displayed, 1250)
    }

    func testDisplayedIntakeReturnsZeroAcrossSimulatedDayBoundary() {
        let yesterday = date(year: 2026, month: 7, day: 3, hour: 23)
        let today = date(year: 2026, month: 7, day: 4, hour: 1)
        let resetDay = HydrationProgressCalculator.dayString(for: yesterday)

        let displayed = HydrationProgressCalculator.displayedIntake(
            storedML: 1250,
            lastResetDay: resetDay,
            now: today
        )

        XCTAssertEqual(displayed, 0)
    }

    func testProgressFractionReturnsZeroAtNoProgress() {
        XCTAssertEqual(HydrationProgressCalculator.progressFraction(currentML: 0, goalML: 2000), 0)
    }

    func testProgressFractionReturnsHalfAtFiftyPercentProgress() {
        XCTAssertEqual(HydrationProgressCalculator.progressFraction(currentML: 1000, goalML: 2000), 0.5)
    }

    func testProgressFractionReturnsOneAtGoal() {
        XCTAssertEqual(HydrationProgressCalculator.progressFraction(currentML: 2000, goalML: 2000), 1)
    }

    func testProgressFractionClampsOverGoalToOne() {
        XCTAssertEqual(HydrationProgressCalculator.progressFraction(currentML: 2500, goalML: 2000), 1)
    }

    func testProgressFractionClampsNegativeCurrentToZero() {
        XCTAssertEqual(HydrationProgressCalculator.progressFraction(currentML: -250, goalML: 2000), 0)
    }

    func testProgressFractionReturnsZeroForInvalidGoal() {
        XCTAssertEqual(HydrationProgressCalculator.progressFraction(currentML: 1000, goalML: 0), 0)
        XCTAssertEqual(HydrationProgressCalculator.progressFraction(currentML: 1000, goalML: -2000), 0)
    }

    private func date(year: Int, month: Int, day: Int, hour: Int) -> Date {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.timeZone = TimeZone(identifier: "Asia/Singapore")
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour

        return components.date!
    }
}
