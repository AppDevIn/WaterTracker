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

    func testRollingAverageGoalKeepsValueThatRoundsDownIntoRangeFromAbove() {
        // 5100 / 250 = 20.4, rounds to 20 -> 5000, landing exactly on the accepted
        // ceiling rather than falling back (Swift rounds .5 away from zero, so this
        // deliberately avoids the 5125 half-way case which rounds up to 5250/fallback).
        XCTAssertEqual(HydrationGoalMath.rollingAverageGoal(dailyTotalsML: [5100]), 5000)
    }
}
