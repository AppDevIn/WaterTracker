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
}
