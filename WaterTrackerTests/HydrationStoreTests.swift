import XCTest

@MainActor
final class HydrationStoreTests: XCTestCase {

    private let defaults = UserDefaults(suiteName: AppGroupConstants.suiteName)!

    override func setUp() {
        super.setUp()
        clearAllKeys()
    }

    override func tearDown() {
        clearAllKeys()
        super.tearDown()
    }

    private func clearAllKeys() {
        defaults.removeObject(forKey: AppGroupConstants.Keys.todayTotalML)
        defaults.removeObject(forKey: AppGroupConstants.Keys.lastResetDate)
        defaults.removeObject(forKey: AppGroupConstants.Keys.cachedGoalML)
    }

    // MARK: - Default goal

    func testFreshStoreDefaultsGoalTo2000() {
        let store = HydrationStore()
        XCTAssertEqual(store.cachedGoalML, 2000)
    }

    // MARK: - Intake persistence via property (avoiding logIntake which triggers WidgetKit/Notifications)

    func testTodayTotalMLPersistsToDefaults() {
        // Set lastResetDate to today so init doesn't reset
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.todayTotalML = 250
        XCTAssertEqual(defaults.double(forKey: AppGroupConstants.Keys.todayTotalML), 250)

        store.todayTotalML += 100
        XCTAssertEqual(store.todayTotalML, 350)
        XCTAssertEqual(defaults.double(forKey: AppGroupConstants.Keys.todayTotalML), 350)
    }

    func testPersistedValueSurvivesNewInstance() {
        // Set lastResetDate to today so init doesn't reset
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store1 = HydrationStore()
        store1.todayTotalML = 500

        // A new instance should read the persisted value
        let store2 = HydrationStore()
        XCTAssertEqual(store2.todayTotalML, 500)
    }

    // MARK: - addIntake (the pure mutation logIntake() delegates to)

    func testAddIntakeAddsPositiveAmountAndReturnsTrue() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        let applied = store.addIntake(250)

        XCTAssertTrue(applied)
        XCTAssertEqual(store.todayTotalML, 250)
        XCTAssertEqual(defaults.double(forKey: AppGroupConstants.Keys.todayTotalML), 250)
    }

    func testAddIntakeIgnoresZeroAndReturnsFalse() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        let applied = store.addIntake(0)

        XCTAssertFalse(applied)
        XCTAssertEqual(store.todayTotalML, 0)
    }

    func testAddIntakeIgnoresNegativeAmountAndDoesNotDecrementTotal() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(500)
        let applied = store.addIntake(-500)

        XCTAssertFalse(applied)
        XCTAssertEqual(store.todayTotalML, 500, "a negative amount must never decrement the running total")
    }

    // MARK: - resetIfNewDay

    func testResetIfNewDayZeroesWhenDateDiffers() {
        // Simulate yesterday's date stored
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let yesterdayString = HydrationProgressCalculator.dayString(for: yesterday)
        defaults.set(yesterdayString, forKey: AppGroupConstants.Keys.lastResetDate)
        defaults.set(800.0, forKey: AppGroupConstants.Keys.todayTotalML)

        // Creating a new store triggers resetIfNewDay in init
        let store = HydrationStore()
        XCTAssertEqual(store.todayTotalML, 0)
    }

    func testResetIfNewDayDoesNotZeroWhenDateIsToday() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)
        defaults.set(600.0, forKey: AppGroupConstants.Keys.todayTotalML)

        let store = HydrationStore()
        XCTAssertEqual(store.todayTotalML, 600)
    }

    func testResetIfNewDayUpdatesLastResetDateToToday() {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let yesterdayString = HydrationProgressCalculator.dayString(for: yesterday)
        defaults.set(yesterdayString, forKey: AppGroupConstants.Keys.lastResetDate)
        defaults.set(400.0, forKey: AppGroupConstants.Keys.todayTotalML)

        _ = HydrationStore()

        let storedDate = defaults.string(forKey: AppGroupConstants.Keys.lastResetDate)
        let today = HydrationProgressCalculator.dayString(for: Date())
        XCTAssertEqual(storedDate, today)
    }
}
