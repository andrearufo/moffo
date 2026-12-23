import XCTest
@testable import MoffoCore

final class ChristmasTests: XCTestCase {
    func testChristmasRunsFromDecember8ToEpiphany() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        Pet.calendar = utc
        func christmas(_ month: Int, _ day: Int, _ hour: Int = 12) -> Bool {
            Pet.isChristmas(utc.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!)
        }
        XCTAssertFalse(christmas(12, 7, 23))
        XCTAssertTrue(christmas(12, 8, 0))
        XCTAssertTrue(christmas(12, 31, 23))
        XCTAssertTrue(christmas(1, 6, 23))
        XCTAssertFalse(christmas(1, 7, 0))
        XCTAssertFalse(christmas(7, 25))
    }
}
