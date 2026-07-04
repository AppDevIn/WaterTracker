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
        defaults.removeObject(forKey: AppGroupConstants.Keys.todayLogEntries)
        defaults.removeObject(forKey: AppGroupConstants.Keys.isGoalManuallySet)
        defaults.removeObject(forKey: AppGroupConstants.Keys.lastLogDate)
        defaults.removeObject(forKey: AppGroupConstants.Keys.isGoalFromHealthKit)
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

    // MARK: - addIntake log entries

    func testAddIntakeAppendsEntryWithCorrectDateAndAmount() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        let logDate = Date(timeIntervalSinceReferenceDate: 700_000_000)
        store.addIntake(250, at: logDate)

        XCTAssertEqual(store.todayLogEntries.count, 1)
        XCTAssertEqual(store.todayLogEntries[0].amountML, 250)
        XCTAssertEqual(store.todayLogEntries[0].date, logDate)
    }

    func testAddIntakeZeroAppendsNoEntry() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(0)

        XCTAssertTrue(store.todayLogEntries.isEmpty)
    }

    func testAddIntakeNegativeAppendsNoEntry() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(-100)

        XCTAssertTrue(store.todayLogEntries.isEmpty)
    }

    func testMultipleAddIntakeAppendsEntriesInCallOrder() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        let date1 = Date(timeIntervalSinceReferenceDate: 700_000_000)
        let date2 = Date(timeIntervalSinceReferenceDate: 700_001_000)
        let date3 = Date(timeIntervalSinceReferenceDate: 700_002_000)

        store.addIntake(100, at: date1)
        store.addIntake(250, at: date2)
        store.addIntake(500, at: date3)

        XCTAssertEqual(store.todayLogEntries.count, 3)
        XCTAssertEqual(store.todayLogEntries[0].amountML, 100)
        XCTAssertEqual(store.todayLogEntries[1].amountML, 250)
        XCTAssertEqual(store.todayLogEntries[2].amountML, 500)
        XCTAssertEqual(store.todayLogEntries[0].date, date1)
        XCTAssertEqual(store.todayLogEntries[1].date, date2)
        XCTAssertEqual(store.todayLogEntries[2].date, date3)
    }

    func testTodayLogEntriesPersistAcrossNewInstance() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store1 = HydrationStore()
        let logDate = Date(timeIntervalSinceReferenceDate: 700_000_000)
        store1.addIntake(300, at: logDate)

        let store2 = HydrationStore()
        XCTAssertEqual(store2.todayLogEntries.count, 1)
        XCTAssertEqual(store2.todayLogEntries[0].amountML, 300)
        XCTAssertEqual(store2.todayLogEntries[0].date, logDate)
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

    func testResetIfNewDayClearsEntriesWhenDateDiffers() {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let yesterdayString = HydrationProgressCalculator.dayString(for: yesterday)
        defaults.set(yesterdayString, forKey: AppGroupConstants.Keys.lastResetDate)
        defaults.set(500.0, forKey: AppGroupConstants.Keys.todayTotalML)

        // Seed stale entries
        let staleEntries = [HydrationLogEntry(date: yesterday, amountML: 500)]
        let data = try! JSONEncoder().encode(staleEntries)
        defaults.set(data, forKey: AppGroupConstants.Keys.todayLogEntries)

        let store = HydrationStore()
        XCTAssertTrue(store.todayLogEntries.isEmpty, "entries should be cleared on day rollover")
    }

    func testResetIfNewDayPreservesEntriesWhenDateIsToday() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)
        defaults.set(300.0, forKey: AppGroupConstants.Keys.todayTotalML)

        let entries = [HydrationLogEntry(date: Date(), amountML: 300)]
        let data = try! JSONEncoder().encode(entries)
        defaults.set(data, forKey: AppGroupConstants.Keys.todayLogEntries)

        let store = HydrationStore()
        XCTAssertEqual(store.todayLogEntries.count, 1)
        XCTAssertEqual(store.todayLogEntries[0].amountML, 300)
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

    // MARK: - Goal-reached celebration flag (via addIntake, which is side-effect-free)

    func testAddIntakeSetsJustReachedGoalTodayWhenCrossingGoal() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)
        defaults.set(1800.0, forKey: AppGroupConstants.Keys.todayTotalML)
        defaults.set(2000.0, forKey: AppGroupConstants.Keys.cachedGoalML)

        let store = HydrationStore()
        XCTAssertFalse(store.justReachedGoalToday)

        store.addIntake(250)  // 1800 + 250 = 2050 >= 2000
        XCTAssertTrue(store.justReachedGoalToday, "should be true after crossing the goal")
    }

    func testAddIntakeDoesNotSetFlagWhenAlreadyAboveGoal() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)
        defaults.set(2100.0, forKey: AppGroupConstants.Keys.todayTotalML)
        defaults.set(2000.0, forKey: AppGroupConstants.Keys.cachedGoalML)

        let store = HydrationStore()
        store.addIntake(250)  // 2100 + 250 = 2350, but was already above 2000
        XCTAssertFalse(store.justReachedGoalToday, "should not re-trigger when already above goal")
    }

    func testAddIntakeDoesNotSetFlagWhenStillBelowGoal() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)
        defaults.set(500.0, forKey: AppGroupConstants.Keys.todayTotalML)
        defaults.set(2000.0, forKey: AppGroupConstants.Keys.cachedGoalML)

        let store = HydrationStore()
        store.addIntake(250)  // 500 + 250 = 750, still below 2000
        XCTAssertFalse(store.justReachedGoalToday)
    }

    func testAcknowledgeCelebrationClearsFlag() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)
        defaults.set(1900.0, forKey: AppGroupConstants.Keys.todayTotalML)
        defaults.set(2000.0, forKey: AppGroupConstants.Keys.cachedGoalML)

        let store = HydrationStore()
        store.addIntake(250)  // crosses goal
        XCTAssertTrue(store.justReachedGoalToday)

        store.acknowledgeCelebration()
        XCTAssertFalse(store.justReachedGoalToday, "acknowledge should clear the flag")
    }

    // MARK: - Manual goal (setManualGoal / resetToAutoGoal)

    func testSetManualGoalUpdatesCachedGoalMLAndFlag() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        XCTAssertFalse(store.isGoalManuallySet)

        store.setManualGoal(3000)
        XCTAssertEqual(store.cachedGoalML, 3000)
        XCTAssertTrue(store.isGoalManuallySet)
    }

    func testSetManualGoalPersistsFlagAcrossNewInstance() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store1 = HydrationStore()
        store1.setManualGoal(2500)

        let store2 = HydrationStore()
        XCTAssertTrue(store2.isGoalManuallySet)
        XCTAssertEqual(store2.cachedGoalML, 2500)
    }

    func testResetToAutoGoalClearsFlagButLeavesCachedGoalML() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.setManualGoal(3500)
        XCTAssertTrue(store.isGoalManuallySet)
        XCTAssertEqual(store.cachedGoalML, 3500)

        store.resetToAutoGoal()
        XCTAssertFalse(store.isGoalManuallySet, "resetToAutoGoal should clear the manual flag")
        XCTAssertEqual(store.cachedGoalML, 3500, "cachedGoalML should remain unchanged until next HealthKit fetch")
    }

    func testResetToAutoGoalPersistsFlagClearAcrossNewInstance() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store1 = HydrationStore()
        store1.setManualGoal(2750)
        store1.resetToAutoGoal()

        let store2 = HydrationStore()
        XCTAssertFalse(store2.isGoalManuallySet)
    }

    func testIsGoalManuallySetDefaultsToFalse() {
        let store = HydrationStore()
        XCTAssertFalse(store.isGoalManuallySet)
    }

    // MARK: - shared singleton

    func testSharedReturnsSameInstanceEveryTime() {
        // Production code (WaterTrackerApp's @StateObject and NotificationActionHandler's
        // LOG_250 handler) must observe/mutate the exact same object, or a notification-action
        // log can be silently lost when the live UI's separate instance later overwrites it.
        XCTAssertTrue(HydrationStore.shared === HydrationStore.shared)
    }

    func testMutatingSharedIsVisibleThroughSharedElsewhere() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)
        HydrationStore.shared.todayTotalML = 0

        HydrationStore.shared.addIntake(250)

        // A second reference to `.shared` (simulating a different call site, e.g. the
        // notification delegate vs. the app's @StateObject) must see the same mutation,
        // since it's literally the same object - not just the same persisted UserDefaults value.
        XCTAssertEqual(HydrationStore.shared.todayTotalML, 250)
    }

    // MARK: - Beverage type / hydration multiplier

    func testAddIntakeWithAlcoholAppliesHalfMultiplierToTotal() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(250, drinkType: .alcohol)

        // Effective = 250 * 0.5 = 125
        XCTAssertEqual(store.todayTotalML, 125, accuracy: 0.001)
    }

    func testAddIntakeWithAlcoholStoresRawAmountInEntry() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(250, drinkType: .alcohol)

        XCTAssertEqual(store.todayLogEntries.count, 1)
        XCTAssertEqual(store.todayLogEntries[0].amountML, 250, "raw amount should be stored, not effective")
        XCTAssertEqual(store.todayLogEntries[0].drinkType, .alcohol)
    }

    func testAddIntakeWithCoffeeAppliesFullMultiplierToTotal() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(300, drinkType: .coffee)

        // Coffee multiplier is 1.0, so effective == raw
        XCTAssertEqual(store.todayTotalML, 300, accuracy: 0.001)
        XCTAssertEqual(store.todayLogEntries[0].drinkType, .coffee)
    }

    func testAddIntakeDefaultDrinkTypeIsWater() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(250) // No drinkType argument — should default to .water

        XCTAssertEqual(store.todayTotalML, 250, "water multiplier is 1.0")
        XCTAssertEqual(store.todayLogEntries[0].drinkType, .water)
    }

    func testMixedBeverageTypesAccumulateCorrectly() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(500, drinkType: .water)      // +500
        store.addIntake(250, drinkType: .coffee)     // +250
        store.addIntake(200, drinkType: .alcohol)    // +100

        XCTAssertEqual(store.todayTotalML, 850, accuracy: 0.001)
        XCTAssertEqual(store.todayLogEntries.count, 3)
    }

    // MARK: - Backward-compatible JSON decode (missing drinkType key)

    func testDecodingEntryWithoutDrinkTypeKeyDefaultsToWater() throws {
        // Simulate old persisted data: JSON without the "drinkType" key
        let json = """
        {
            "id": "E621E1F8-C36C-495A-93FC-0C247A3E6E5F",
            "date": 700000000,
            "amountML": 250
        }
        """.data(using: .utf8)!

        let decoder = JSONDecoder()
        let entry = try decoder.decode(HydrationLogEntry.self, from: json)

        XCTAssertEqual(entry.amountML, 250)
        XCTAssertEqual(entry.drinkType, .water, "missing drinkType should default to .water")
    }

    func testDecodingEntryWithDrinkTypeKeyPreservesValue() throws {
        let json = """
        {
            "id": "E621E1F8-C36C-495A-93FC-0C247A3E6E5F",
            "date": 700000000,
            "amountML": 200,
            "drinkType": "alcohol"
        }
        """.data(using: .utf8)!

        let decoder = JSONDecoder()
        let entry = try decoder.decode(HydrationLogEntry.self, from: json)

        XCTAssertEqual(entry.amountML, 200)
        XCTAssertEqual(entry.drinkType, .alcohol)
    }

    // MARK: - Goal source tracking (isGoalFromHealthKit)

    func testIsGoalFromHealthKitDefaultsToFalse() {
        let store = HydrationStore()
        XCTAssertFalse(store.isGoalFromHealthKit)
    }

    func testIsGoalFromHealthKitPersistsAcrossNewInstance() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store1 = HydrationStore()
        store1.isGoalFromHealthKit = true

        let store2 = HydrationStore()
        XCTAssertTrue(store2.isGoalFromHealthKit)
    }

    func testSetManualGoalSetsIsGoalFromHealthKitToFalse() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.isGoalFromHealthKit = true
        XCTAssertTrue(store.isGoalFromHealthKit)

        store.setManualGoal(3000)
        XCTAssertFalse(store.isGoalFromHealthKit, "manual goal override must clear the HealthKit source flag")
    }

    func testApplyFetchedGoalUpdatesGoalAndSourceFlag() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.applyFetchedGoal(GoalFetchResult(goalML: 2500, isFromHealthKit: true))

        XCTAssertEqual(store.cachedGoalML, 2500)
        XCTAssertTrue(store.isGoalFromHealthKit)
    }

    func testApplyFetchedGoalWithFallbackSetsFlagToFalse() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.isGoalFromHealthKit = true  // simulate a previous successful fetch
        store.applyFetchedGoal(GoalFetchResult(goalML: 2000, isFromHealthKit: false))

        XCTAssertEqual(store.cachedGoalML, 2000)
        XCTAssertFalse(store.isGoalFromHealthKit, "a fallback result should clear the HealthKit flag")
    }

    func testResetToAutoGoalDoesNotSetIsGoalFromHealthKitToTrue() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.setManualGoal(3000)
        XCTAssertFalse(store.isGoalFromHealthKit)

        store.resetToAutoGoal()
        XCTAssertFalse(store.isGoalFromHealthKit, "resetToAutoGoal should not set isGoalFromHealthKit; only a real fetch should")
    }

    // MARK: - deleteEntry (pure, side-effect-free)

    func testDeleteEntrySubtractsEffectiveAmountForAlcohol() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        // Log 500 mL alcohol -> effective = 250
        store.addIntake(500, drinkType: .alcohol)
        XCTAssertEqual(store.todayTotalML, 250, accuracy: 0.001)
        XCTAssertEqual(store.todayLogEntries.count, 1)

        let entry = store.todayLogEntries[0]
        let result = store.deleteEntry(entry)

        XCTAssertTrue(result)
        XCTAssertEqual(store.todayTotalML, 0, accuracy: 0.001, "should subtract effective (250), not raw (500)")
        XCTAssertTrue(store.todayLogEntries.isEmpty)
    }

    func testDeleteEntrySubtractsEffectiveAmountForWater() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(300, drinkType: .water)
        store.addIntake(200, drinkType: .water)
        XCTAssertEqual(store.todayTotalML, 500, accuracy: 0.001)

        let entry = store.todayLogEntries[0] // 300 mL water
        let result = store.deleteEntry(entry)

        XCTAssertTrue(result)
        XCTAssertEqual(store.todayTotalML, 200, accuracy: 0.001)
        XCTAssertEqual(store.todayLogEntries.count, 1)
    }

    func testDeleteEntryNonexistentIdIsNoOp() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(250)
        XCTAssertEqual(store.todayTotalML, 250)
        XCTAssertEqual(store.todayLogEntries.count, 1)

        let fakeEntry = HydrationLogEntry(date: Date(), amountML: 250)
        let result = store.deleteEntry(fakeEntry)

        XCTAssertFalse(result)
        XCTAssertEqual(store.todayTotalML, 250, "should be unchanged on no-op")
        XCTAssertEqual(store.todayLogEntries.count, 1)
    }

    func testDeleteEntryClampsAtZero() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(100, drinkType: .water)
        // Manually corrupt total to simulate an inconsistent state
        store.todayTotalML = 50

        let entry = store.todayLogEntries[0] // effective = 100
        let result = store.deleteEntry(entry)

        XCTAssertTrue(result)
        XCTAssertEqual(store.todayTotalML, 0, "should clamp at zero, not go negative")
    }

    // MARK: - updateEntry (pure, side-effect-free)

    func testUpdateEntryIncreasesAmount() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(200, drinkType: .water)
        XCTAssertEqual(store.todayTotalML, 200, accuracy: 0.001)

        let entry = store.todayLogEntries[0]
        let result = store.updateEntry(entry, newAmountML: 500, newDrinkType: .water)

        XCTAssertTrue(result)
        // Old effective = 200, new effective = 500, delta = +300
        XCTAssertEqual(store.todayTotalML, 500, accuracy: 0.001)
        XCTAssertEqual(store.todayLogEntries[0].amountML, 500)
        XCTAssertEqual(store.todayLogEntries[0].drinkType, .water)
    }

    func testUpdateEntryDecreasesAmount() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(500, drinkType: .water)
        XCTAssertEqual(store.todayTotalML, 500, accuracy: 0.001)

        let entry = store.todayLogEntries[0]
        let result = store.updateEntry(entry, newAmountML: 200, newDrinkType: .water)

        XCTAssertTrue(result)
        // Old effective = 500, new effective = 200, delta = -300
        XCTAssertEqual(store.todayTotalML, 200, accuracy: 0.001)
        XCTAssertEqual(store.todayLogEntries[0].amountML, 200)
    }

    func testUpdateEntryChangeDrinkTypeAdjustsTotal() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(400, drinkType: .water) // effective = 400
        XCTAssertEqual(store.todayTotalML, 400, accuracy: 0.001)

        let entry = store.todayLogEntries[0]
        // Change to alcohol (same raw amount) - effective becomes 400*0.5 = 200
        let result = store.updateEntry(entry, newAmountML: 400, newDrinkType: .alcohol)

        XCTAssertTrue(result)
        // Old effective = 400, new effective = 200
        XCTAssertEqual(store.todayTotalML, 200, accuracy: 0.001)
        XCTAssertEqual(store.todayLogEntries[0].drinkType, .alcohol)
        XCTAssertEqual(store.todayLogEntries[0].amountML, 400)
    }

    func testUpdateEntryChangeDrinkTypeFromAlcoholToWaterIncreasesTotal() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(400, drinkType: .alcohol) // effective = 200
        XCTAssertEqual(store.todayTotalML, 200, accuracy: 0.001)

        let entry = store.todayLogEntries[0]
        // Change to water (same raw amount) - effective becomes 400*1.0 = 400
        let result = store.updateEntry(entry, newAmountML: 400, newDrinkType: .water)

        XCTAssertTrue(result)
        // Old effective = 200, new effective = 400
        XCTAssertEqual(store.todayTotalML, 400, accuracy: 0.001)
        XCTAssertEqual(store.todayLogEntries[0].drinkType, .water)
    }

    func testUpdateEntryRejectsNonPositiveAmount() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(300, drinkType: .water)

        let entry = store.todayLogEntries[0]

        let resultZero = store.updateEntry(entry, newAmountML: 0, newDrinkType: .water)
        XCTAssertFalse(resultZero)
        XCTAssertEqual(store.todayTotalML, 300, accuracy: 0.001, "should be unchanged on rejected update")
        XCTAssertEqual(store.todayLogEntries[0].amountML, 300)

        let resultNeg = store.updateEntry(entry, newAmountML: -100, newDrinkType: .water)
        XCTAssertFalse(resultNeg)
        XCTAssertEqual(store.todayTotalML, 300, accuracy: 0.001)
    }

    func testUpdateEntryNonexistentIdIsNoOp() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(250, drinkType: .water)

        let fakeEntry = HydrationLogEntry(date: Date(), amountML: 250)
        let result = store.updateEntry(fakeEntry, newAmountML: 500, newDrinkType: .water)

        XCTAssertFalse(result)
        XCTAssertEqual(store.todayTotalML, 250, accuracy: 0.001, "should be unchanged on no-op")
        XCTAssertEqual(store.todayLogEntries.count, 1)
        XCTAssertEqual(store.todayLogEntries[0].amountML, 250)
    }

    func testUpdateEntryClampsAtZero() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        store.addIntake(500, drinkType: .water)
        // Manually corrupt total to simulate an inconsistent state
        store.todayTotalML = 100

        let entry = store.todayLogEntries[0]
        // Old effective = 500, new effective = 25 -> delta would be 100 - 500 + 25 = -375 -> clamp to 0
        let result = store.updateEntry(entry, newAmountML: 25, newDrinkType: .water)

        XCTAssertTrue(result)
        XCTAssertEqual(store.todayTotalML, 0, "should clamp at zero, not go negative")
    }

    func testUpdateEntryPreservesOriginalIdAndDate() {
        let today = HydrationProgressCalculator.dayString(for: Date())
        defaults.set(today, forKey: AppGroupConstants.Keys.lastResetDate)

        let store = HydrationStore()
        let logDate = Date(timeIntervalSinceReferenceDate: 700_000_000)
        store.addIntake(250, drinkType: .water, at: logDate)

        let entry = store.todayLogEntries[0]
        let originalId = entry.id

        store.updateEntry(entry, newAmountML: 500, newDrinkType: .coffee)

        XCTAssertEqual(store.todayLogEntries[0].id, originalId, "id must be preserved")
        XCTAssertEqual(store.todayLogEntries[0].date, logDate, "date must be preserved")
        XCTAssertEqual(store.todayLogEntries[0].amountML, 500)
        XCTAssertEqual(store.todayLogEntries[0].drinkType, .coffee)
    }
}
