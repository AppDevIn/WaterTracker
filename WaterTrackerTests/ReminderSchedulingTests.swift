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
}
