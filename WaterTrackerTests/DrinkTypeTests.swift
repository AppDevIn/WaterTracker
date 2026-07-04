import XCTest

final class DrinkTypeTests: XCTestCase {

    // MARK: - Multipliers

    func testWaterMultiplierIsOne() {
        XCTAssertEqual(DrinkType.water.hydrationMultiplier, 1.0)
    }

    func testCoffeeMultiplierIsOne() {
        XCTAssertEqual(DrinkType.coffee.hydrationMultiplier, 1.0)
    }

    func testTeaMultiplierIsOne() {
        XCTAssertEqual(DrinkType.tea.hydrationMultiplier, 1.0)
    }

    func testSportsDrinkMultiplierIsOne() {
        XCTAssertEqual(DrinkType.sportsDrink.hydrationMultiplier, 1.0)
    }

    func testAlcoholMultiplierIsHalf() {
        XCTAssertEqual(DrinkType.alcohol.hydrationMultiplier, 0.5)
    }

    // MARK: - Display Names

    func testDisplayNames() {
        XCTAssertEqual(DrinkType.water.displayName, "Water")
        XCTAssertEqual(DrinkType.coffee.displayName, "Coffee")
        XCTAssertEqual(DrinkType.tea.displayName, "Tea")
        XCTAssertEqual(DrinkType.sportsDrink.displayName, "Sports Drink")
        XCTAssertEqual(DrinkType.alcohol.displayName, "Alcohol")
    }

    // MARK: - System Image Names

    func testSystemImageNames() {
        XCTAssertEqual(DrinkType.water.systemImageName, "drop.fill")
        XCTAssertEqual(DrinkType.coffee.systemImageName, "cup.and.saucer.fill")
        XCTAssertEqual(DrinkType.tea.systemImageName, "leaf.fill")
        XCTAssertEqual(DrinkType.sportsDrink.systemImageName, "figure.run")
        XCTAssertEqual(DrinkType.alcohol.systemImageName, "wineglass.fill")
    }

    // MARK: - CaseIterable

    func testAllCasesContainsFiveBeverages() {
        XCTAssertEqual(DrinkType.allCases.count, 5)
    }

    // MARK: - Codable round-trip

    func testCodableRoundTrip() throws {
        for drinkType in DrinkType.allCases {
            let encoded = try JSONEncoder().encode(drinkType)
            let decoded = try JSONDecoder().decode(DrinkType.self, from: encoded)
            XCTAssertEqual(decoded, drinkType)
        }
    }
}
