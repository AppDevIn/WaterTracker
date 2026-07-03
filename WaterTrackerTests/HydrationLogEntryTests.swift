import XCTest

final class HydrationLogEntryTests: XCTestCase {

    func testCodableRoundTrip() throws {
        let original = HydrationLogEntry(
            id: UUID(uuidString: "12345678-1234-1234-1234-123456789ABC")!,
            date: Date(timeIntervalSinceReferenceDate: 700_000_000),
            amountML: 250
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(HydrationLogEntry.self, from: data)

        XCTAssertEqual(decoded.id, original.id)
        XCTAssertEqual(decoded.date, original.date)
        XCTAssertEqual(decoded.amountML, original.amountML)
    }

    func testEquatable() {
        let id = UUID()
        let date = Date()
        let a = HydrationLogEntry(id: id, date: date, amountML: 100)
        let b = HydrationLogEntry(id: id, date: date, amountML: 100)
        XCTAssertEqual(a, b)
    }
}
