import XCTest

final class HydrationColorInterpolationTests: XCTestCase {

    private let accuracy = 0.001

    func testProgressZeroReturnsLightEndpoint() {
        let (r, g, b) = HydrationColorInterpolation.waterColorComponents(forProgress: 0.0)
        XCTAssertEqual(r, 0.68, accuracy: accuracy)
        XCTAssertEqual(g, 0.85, accuracy: accuracy)
        XCTAssertEqual(b, 0.98, accuracy: accuracy)
    }

    func testProgressOneReturnsDarkEndpoint() {
        let (r, g, b) = HydrationColorInterpolation.waterColorComponents(forProgress: 1.0)
        XCTAssertEqual(r, 0.0, accuracy: accuracy)
        XCTAssertEqual(g, 0.25, accuracy: accuracy)
        XCTAssertEqual(b, 0.65, accuracy: accuracy)
    }

    func testProgressHalfReturnsMidpoint() {
        let (r, g, b) = HydrationColorInterpolation.waterColorComponents(forProgress: 0.5)
        // Midpoint = average of both endpoints per channel
        XCTAssertEqual(r, (0.68 + 0.0) / 2.0, accuracy: accuracy)
        XCTAssertEqual(g, (0.85 + 0.25) / 2.0, accuracy: accuracy)
        XCTAssertEqual(b, (0.98 + 0.65) / 2.0, accuracy: accuracy)
    }

    func testNegativeProgressClampedToZero() {
        let (r, g, b) = HydrationColorInterpolation.waterColorComponents(forProgress: -0.5)
        let (r0, g0, b0) = HydrationColorInterpolation.waterColorComponents(forProgress: 0.0)
        XCTAssertEqual(r, r0, accuracy: accuracy)
        XCTAssertEqual(g, g0, accuracy: accuracy)
        XCTAssertEqual(b, b0, accuracy: accuracy)
    }

    func testProgressAboveOneClampedToOne() {
        let (r, g, b) = HydrationColorInterpolation.waterColorComponents(forProgress: 1.5)
        let (r1, g1, b1) = HydrationColorInterpolation.waterColorComponents(forProgress: 1.0)
        XCTAssertEqual(r, r1, accuracy: accuracy)
        XCTAssertEqual(g, g1, accuracy: accuracy)
        XCTAssertEqual(b, b1, accuracy: accuracy)
    }
}
