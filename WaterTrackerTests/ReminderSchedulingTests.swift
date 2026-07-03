import XCTest

final class ReminderSchedulingTests: XCTestCase {

    // MARK: - shouldSchedule

    func testShouldScheduleTrueWhenBehindGoal() {
        XCTAssertTrue(ReminderScheduling.shouldSchedule(currentML: 500, goal: 2000))
    }

    func testShouldScheduleFalseWhenGoalExactlyMet() {
        XCTAssertFalse(ReminderScheduling.shouldSchedule(currentML: 2000, goal: 2000))
    }

    func testShouldScheduleFalseWhenGoalExceeded() {
        XCTAssertFalse(ReminderScheduling.shouldSchedule(currentML: 2500, goal: 2000))
    }

    // MARK: - remainingSlotsToday

    func testRemainingSlotsExcludesPastSlotsAndKeepsFutureOnes() {
        let calendar = fixedCalendar()
        // 13:30 today: 08:00, 10:00, 12:00 are past; 14:00, 16:00, 18:00, 20:00 remain.
        let now = date(hour: 13, minute: 30, calendar: calendar)

        let remaining = ReminderScheduling.remainingSlotsToday(now: now, calendar: calendar)

        XCTAssertEqual(remaining, [
            ReminderSlot(hour: 14, minute: 0),
            ReminderSlot(hour: 16, minute: 0),
            ReminderSlot(hour: 18, minute: 0),
            ReminderSlot(hour: 20, minute: 0),
        ])
    }

    func testRemainingSlotsEmptyAfterLastSlotOfTheDay() {
        let calendar = fixedCalendar()
        let now = date(hour: 21, minute: 0, calendar: calendar)

        XCTAssertTrue(ReminderScheduling.remainingSlotsToday(now: now, calendar: calendar).isEmpty)
    }

    func testRemainingSlotsIncludesAllSlotsBeforeFirstOfTheDay() {
        let calendar = fixedCalendar()
        let now = date(hour: 6, minute: 0, calendar: calendar)

        XCTAssertEqual(ReminderScheduling.remainingSlotsToday(now: now, calendar: calendar), ReminderScheduling.dailySlots)
    }

    func testRemainingSlotsExactlyAtASlotTimeExcludesThatSlot() {
        // A slot at exactly `now` is not "in the future", so it should be excluded.
        let calendar = fixedCalendar()
        let now = date(hour: 14, minute: 0, calendar: calendar)

        let remaining = ReminderScheduling.remainingSlotsToday(now: now, calendar: calendar)

        XCTAssertFalse(remaining.contains(ReminderSlot(hour: 14, minute: 0)))
        XCTAssertTrue(remaining.contains(ReminderSlot(hour: 16, minute: 0)))
    }

    // MARK: - identifier(for:prefix:)

    func testIdentifierFormatsHourAndMinuteWithLeadingZeros() {
        XCTAssertEqual(
            ReminderScheduling.identifier(for: ReminderSlot(hour: 8, minute: 0), prefix: "hydration_reminder_"),
            "hydration_reminder_08:00"
        )
    }

    // MARK: - Helpers

    private func fixedCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Singapore")!
        return calendar
    }

    private func date(hour: Int, minute: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 7, day: 4, hour: hour, minute: minute))!
    }

    // MARK: - expectedIntake

    func testExpectedIntakeAtWakeHourIsZero() {
        let calendar = fixedCalendar()
        let now = date(hour: 8, minute: 0, calendar: calendar)
        let result = ReminderScheduling.expectedIntake(now: now, goalML: 2000, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, 0, accuracy: 0.01)
    }

    func testExpectedIntakeAtSleepHourIsFullGoal() {
        let calendar = fixedCalendar()
        let now = date(hour: 22, minute: 0, calendar: calendar)
        let result = ReminderScheduling.expectedIntake(now: now, goalML: 2000, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, 2000, accuracy: 0.01)
    }

    func testExpectedIntakeAtMidpointIsRoughlyHalfGoal() {
        let calendar = fixedCalendar()
        // Midpoint of 08:00–22:00 is 15:00 (7 hours into a 14-hour window)
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.expectedIntake(now: now, goalML: 2000, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, 1000, accuracy: 0.01)
    }

    func testExpectedIntakeBeforeWakeHourIsZero() {
        let calendar = fixedCalendar()
        let now = date(hour: 6, minute: 30, calendar: calendar)
        let result = ReminderScheduling.expectedIntake(now: now, goalML: 2000, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, 0, accuracy: 0.01)
    }

    func testExpectedIntakeAfterSleepHourIsFullGoal() {
        let calendar = fixedCalendar()
        let now = date(hour: 23, minute: 30, calendar: calendar)
        let result = ReminderScheduling.expectedIntake(now: now, goalML: 2000, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, 2000, accuracy: 0.01)
    }

    func testExpectedIntakeZeroGoalReturnsZero() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        XCTAssertEqual(ReminderScheduling.expectedIntake(now: now, goalML: 0, wakeHour: 8, sleepHour: 22, calendar: calendar), 0)
    }

    func testExpectedIntakeNegativeGoalReturnsZero() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        XCTAssertEqual(ReminderScheduling.expectedIntake(now: now, goalML: -500, wakeHour: 8, sleepHour: 22, calendar: calendar), 0)
    }

    func testExpectedIntakeWakeEqualsSleepReturnsZero() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        XCTAssertEqual(ReminderScheduling.expectedIntake(now: now, goalML: 2000, wakeHour: 10, sleepHour: 10, calendar: calendar), 0)
    }

    func testExpectedIntakeWakeAfterSleepReturnsZero() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        XCTAssertEqual(ReminderScheduling.expectedIntake(now: now, goalML: 2000, wakeHour: 22, sleepHour: 8, calendar: calendar), 0)
    }

    // MARK: - isBehindPace

    func testIsBehindPaceTrueWhenFarBelowExpected() {
        let calendar = fixedCalendar()
        // At 15:00, expected is 1000 mL. With grace 200, behind if < 800.
        let now = date(hour: 15, minute: 0, calendar: calendar)
        XCTAssertTrue(ReminderScheduling.isBehindPace(currentML: 500, now: now, goalML: 2000, graceML: 200, wakeHour: 8, sleepHour: 22, calendar: calendar))
    }

    func testIsBehindPaceFalseWhenWithinGrace() {
        let calendar = fixedCalendar()
        // At 15:00, expected is 1000 mL. With grace 200, NOT behind if >= 800.
        let now = date(hour: 15, minute: 0, calendar: calendar)
        XCTAssertFalse(ReminderScheduling.isBehindPace(currentML: 850, now: now, goalML: 2000, graceML: 200, wakeHour: 8, sleepHour: 22, calendar: calendar))
    }

    func testIsBehindPaceFalseWhenExactlyAtGraceBoundary() {
        let calendar = fixedCalendar()
        // At 15:00, expected is 1000. Grace 200 → threshold is 800. Exactly at 800 → NOT behind.
        let now = date(hour: 15, minute: 0, calendar: calendar)
        XCTAssertFalse(ReminderScheduling.isBehindPace(currentML: 800, now: now, goalML: 2000, graceML: 200, wakeHour: 8, sleepHour: 22, calendar: calendar))
    }

    func testIsBehindPaceFalseWhenAboveExpected() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        XCTAssertFalse(ReminderScheduling.isBehindPace(currentML: 1500, now: now, goalML: 2000, graceML: 200, wakeHour: 8, sleepHour: 22, calendar: calendar))
    }

    // MARK: - nextReminderDelay

    func testNextReminderDelayNilWhenGoalMet() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.nextReminderDelay(currentML: 2000, goalML: 2000, lastLogDate: now, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertNil(result)
    }

    func testNextReminderDelayNilWhenGoalExceeded() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.nextReminderDelay(currentML: 2500, goalML: 2000, lastLogDate: now, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertNil(result)
    }

    func testNextReminderDelayNilBeforeWakeHour() {
        let calendar = fixedCalendar()
        let now = date(hour: 6, minute: 0, calendar: calendar)
        let result = ReminderScheduling.nextReminderDelay(currentML: 0, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertNil(result)
    }

    func testNextReminderDelayNilAtSleepHour() {
        let calendar = fixedCalendar()
        let now = date(hour: 22, minute: 0, calendar: calendar)
        let result = ReminderScheduling.nextReminderDelay(currentML: 500, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertNil(result)
    }

    func testNextReminderDelayNilAfterSleepHour() {
        let calendar = fixedCalendar()
        let now = date(hour: 23, minute: 30, calendar: calendar)
        let result = ReminderScheduling.nextReminderDelay(currentML: 500, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertNil(result)
    }

    func testNextReminderDelayShorterWhenBehindPace() {
        let calendar = fixedCalendar()
        // At 15:00, expected 1000. currentML 500 with grace 200 → behind pace (500 < 800)
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.nextReminderDelay(currentML: 500, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, 2700) // 45 minutes
    }

    func testNextReminderDelayLongerWhenOnPace() {
        let calendar = fixedCalendar()
        // At 15:00, expected 1000. currentML 900 with grace 200 → on pace (900 >= 800)
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.nextReminderDelay(currentML: 900, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, 7200) // 120 minutes
    }

    func testNextReminderDelayNilWhenWakeEqualsSleep() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.nextReminderDelay(currentML: 500, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 10, sleepHour: 10, calendar: calendar)
        XCTAssertNil(result)
    }

    // MARK: - upcomingReminderDelays

    func testUpcomingReminderDelaysEmptyWhenGoalMet() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.upcomingReminderDelays(currentML: 2000, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertTrue(result.isEmpty)
    }

    func testUpcomingReminderDelaysEmptyOutsideWakingWindow() {
        let calendar = fixedCalendar()
        let now = date(hour: 23, minute: 0, calendar: calendar)
        let result = ReminderScheduling.upcomingReminderDelays(currentML: 500, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertTrue(result.isEmpty)
    }

    func testUpcomingReminderDelaysUsesShortSpacingWhenBehindPace() {
        let calendar = fixedCalendar()
        // At 15:00 (7h into an 8-22 window), expected ~1000; currentML 500 is behind pace.
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.upcomingReminderDelays(currentML: 500, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertFalse(result.isEmpty)
        XCTAssertEqual(result.first, 2700) // 45 min spacing when behind pace
        // Every entry must land strictly before sleepHour (22:00, i.e. 420 min from 15:00).
        for delay in result {
            XCTAssertLessThan(delay, 7 * 3600)
        }
    }

    func testUpcomingReminderDelaysUsesLongSpacingWhenOnPace() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.upcomingReminderDelays(currentML: 900, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertFalse(result.isEmpty)
        XCTAssertEqual(result.first, 7200) // 120 min spacing when on pace
    }

    func testUpcomingReminderDelaysNeverExceedsWakingWindow() {
        let calendar = fixedCalendar()
        // Close to sleepHour: only ~30 minutes of waking window remain.
        let now = date(hour: 21, minute: 30, calendar: calendar)
        let result = ReminderScheduling.upcomingReminderDelays(currentML: 100, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        // A 45-minute-spaced reminder from 21:30 would land at 22:15, past sleepHour — must be excluded.
        XCTAssertTrue(result.isEmpty)
    }

    func testUpcomingReminderDelaysRespectsMaxCount() {
        let calendar = fixedCalendar()
        // From wake hour with a huge window, on-pace spacing (120 min) could produce many
        // entries before sleepHour — confirm maxCount caps it.
        let now = date(hour: 8, minute: 0, calendar: calendar)
        let result = ReminderScheduling.upcomingReminderDelays(currentML: 0, goalML: 2000, lastLogDate: nil, now: now, wakeHour: 0, sleepHour: 23, calendar: calendar, maxCount: 3)
        XCTAssertLessThanOrEqual(result.count, 3)
    }

    func testUpcomingReminderDelaysPushesFirstDelayPastRecentLog() throws {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        // Logged 10 minutes ago (600s); behind-pace spacing is 2700s, so first delay
        // should be pushed to 2700 - 600 = 2100s rather than the full 2700s.
        let lastLogDate = now.addingTimeInterval(-600)
        let result = ReminderScheduling.upcomingReminderDelays(currentML: 500, goalML: 2000, lastLogDate: lastLogDate, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        let first = try XCTUnwrap(result.first)
        XCTAssertEqual(first, 2100, accuracy: 0.01)
    }

    func testUpcomingReminderDelaysIgnoresStaleLastLogDate() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        // Logged over an hour ago — beyond the spacing window, should not affect the first delay.
        let lastLogDate = now.addingTimeInterval(-4000)
        let result = ReminderScheduling.upcomingReminderDelays(currentML: 500, goalML: 2000, lastLogDate: lastLogDate, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result.first, 2700)
    }

    // MARK: - paceStatusDescription

    func testPaceStatusDescriptionNilWhenGoalMet() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.paceStatusDescription(currentML: 2000, goalML: 2000, now: now, calendar: calendar)
        XCTAssertNil(result)
    }

    func testPaceStatusDescriptionNilWhenGoalExceeded() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.paceStatusDescription(currentML: 2500, goalML: 2000, now: now, calendar: calendar)
        XCTAssertNil(result)
    }

    func testPaceStatusDescriptionNilWhenGoalZero() {
        let calendar = fixedCalendar()
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.paceStatusDescription(currentML: 500, goalML: 0, now: now, calendar: calendar)
        XCTAssertNil(result)
    }

    func testPaceStatusDescriptionShowsBehindPaceWithDeficit() {
        let calendar = fixedCalendar()
        // At 15:00 (7h into 8-22 window), expected = 2000 * 7/14 = 1000. Behind pace with 500 (deficit = 500).
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.paceStatusDescription(currentML: 500, goalML: 2000, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, "500 mL behind pace")
    }

    func testPaceStatusDescriptionShowsOnTrackWhenOnPace() {
        let calendar = fixedCalendar()
        // At 15:00 expected = 1000. currentML 900 is within the 200 mL grace → on pace.
        let now = date(hour: 15, minute: 0, calendar: calendar)
        let result = ReminderScheduling.paceStatusDescription(currentML: 900, goalML: 2000, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, "On track")
    }

    func testPaceStatusDescriptionBeforeWakeHourShowsOnTrack() {
        let calendar = fixedCalendar()
        // Before 08:00 expectedIntake = 0, so current 0 is not behind (expected - grace = -200, not behind).
        let now = date(hour: 6, minute: 0, calendar: calendar)
        let result = ReminderScheduling.paceStatusDescription(currentML: 0, goalML: 2000, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, "On track")
    }

    func testPaceStatusDescriptionAfterSleepHourBehindPace() {
        let calendar = fixedCalendar()
        // After 22:00 expected = full goalML (2000). currentML 500 → deficit = 1500.
        let now = date(hour: 23, minute: 0, calendar: calendar)
        let result = ReminderScheduling.paceStatusDescription(currentML: 500, goalML: 2000, now: now, wakeHour: 8, sleepHour: 22, calendar: calendar)
        XCTAssertEqual(result, "1500 mL behind pace")
    }
}
