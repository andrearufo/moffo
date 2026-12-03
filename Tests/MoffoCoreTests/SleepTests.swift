import XCTest
@testable import MoffoCore

final class SleepTests: XCTestCase {
    var utc = Calendar(identifier: .gregorian)
    override func setUp() { utc.timeZone = TimeZone(identifier: "UTC")!; Pet.calendar = utc }

    /// 2026-12-02 at `hour`:`minute` UTC.
    func at(_ hour: Int, _ minute: Int = 0, day: Int = 2) -> Date {
        utc.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    /// A hatched pet at a given moment.
    func pet(at date: Date) -> Pet {
        var p = Pet(now: date)
        for _ in 0..<Pet.tapsToHatch { p.tapEgg(now: date) }
        return p
    }

    func testNightIsTenPMToEightAM() {
        XCTAssertTrue(Pet.isNight(at(22)))
        XCTAssertTrue(Pet.isNight(at(3)))
        XCTAssertFalse(Pet.isNight(at(8)))
        XCTAssertFalse(Pet.isNight(at(21, 59)))
    }

    func testNeedsRunAtAQuarterWhileAsleep() {
        var awake = pet(at: at(12)); awake.energy = 20
        var asleep = awake  // 2 hours of sleep: still tired, still asleep
        asleep.toggleSleep()
        awake.advance(to: at(14)); asleep.advance(to: at(14))
        XCTAssertEqual(80 - awake.fullness, 8, accuracy: 0.01)
        XCTAssertEqual(80 - asleep.fullness, 2, accuracy: 0.01)
        XCTAssertEqual(80 - asleep.fun, 1.5, accuracy: 0.01)
    }

    func testRestedAtNightKeepsSleepingUntilMorning() {
        var p = pet(at: at(23)); p.energy = 90; p.toggleSleep()
        p.advance(to: at(7, 59, day: 3))
        XCTAssertEqual(p.activity, .sleeping, "full of energy at night: still asleep")
        XCTAssertEqual(p.energy, 100)
        p.advance(to: at(8, 1, day: 3))
        XCTAssertEqual(p.activity, .idle, "wakes up at 8")
    }

    func testRestedByDayWakesUp() {
        var p = pet(at: at(14)); p.energy = 90; p.toggleSleep()
        p.advance(to: at(15))
        XCTAssertEqual(p.activity, .idle)
    }

    /// The night of Dec 2, from the log: put to bed sick at 22:50 with 10 health, found dead at 3:24.
    func testLastNightNowSurvives() {
        var p = pet(at: at(22, 50))
        p.fullness = 7; p.hygiene = 79; p.energy = 0; p.fun = 0; p.smarts = 0
        p.health = 10; p.sick = true
        p.toggleSleep()
        p.advance(to: at(7, 59, day: 3))
        XCTAssertFalse(p.dead)
        XCTAssertGreaterThan(p.health, 4, "health \(p.health)")
        XCTAssertEqual(p.activity, .sleeping)
    }

    func testAsleepOnlyACriticalMoffoCallsHourly() {
        XCTAssertNil(Pet.repeatDelay(alert: .hungry, sent: 1, asleep: true))
        XCTAssertEqual(Pet.repeatDelay(alert: .critical, sent: 3, asleep: true), 60)
        XCTAssertTrue(Pet.speaksWhileAsleep(.critical))
        XCTAssertTrue(Pet.speaksWhileAsleep(.dead))
        XCTAssertFalse(Pet.speaksWhileAsleep(.hungry))
        XCTAssertFalse(Pet.speaksWhileAsleep(.sickSoon))
    }
}
