import XCTest

final class HydrationGoalMathTests: XCTestCase {
    func testRollingAverageGoalReturnsFallbackForEmptyTotals() {
        XCTAssertEqual(HydrationGoalMath.rollingAverageGoal(dailyTotalsML: []), 2000)
    }

    func testRollingAverageGoalRoundsSingleValueToNearest250ML() {
        XCTAssertEqual(HydrationGoalMath.rollingAverageGoal(dailyTotalsML: [1876]), 2000)
    }

    func testRollingAverageGoalAveragesMultipleValuesBeforeRounding() {
        let goal = HydrationGoalMath.rollingAverageGoal(dailyTotalsML: [1500, 2250, 2600])

        XCTAssertEqual(goal, 2000)
    }

    func testRollingAverageGoalFallsBackWhenRoundedAverageIsBelowMinimum() {
        XCTAssertEqual(HydrationGoalMath.rollingAverageGoal(dailyTotalsML: [200, 300, 400]), 2000)
    }

    func testRollingAverageGoalFallsBackWhenRoundedAverageIsAboveMaximum() {
        XCTAssertEqual(HydrationGoalMath.rollingAverageGoal(dailyTotalsML: [5200, 5400, 5600]), 2000)
    }

    func testRollingAverageGoalKeepsBoundaryValuesWithinAcceptedRange() {
        XCTAssertEqual(HydrationGoalMath.rollingAverageGoal(dailyTotalsML: [500]), 500)
        XCTAssertEqual(HydrationGoalMath.rollingAverageGoal(dailyTotalsML: [5000]), 5000)
    }

    func testRollingAverageGoalKeepsValuesAlreadyOn250MLBoundaries() {
        XCTAssertEqual(HydrationGoalMath.rollingAverageGoal(dailyTotalsML: [1750, 2250]), 2000)
    }
}
