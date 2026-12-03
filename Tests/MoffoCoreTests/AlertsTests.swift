import XCTest
@testable import MoffoCore

final class AlertsTests: XCTestCase {
    override func setUp() { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; Pet.calendar = c }
    let t0 = Date(timeIntervalSince1970: 0)

    func newborn() -> Pet {
        var pet = Pet(now: t0)
        for _ in 0..<Pet.tapsToHatch { pet.tapEgg(now: t0) }
        return pet
    }

    func testEggAndHealthyPetRaiseNothing() {
        XCTAssertEqual(Pet(now: t0).alerts, [])
        XCTAssertEqual(newborn().alerts, [])
    }

    func testWarnsAboutAnHourBeforeSickness() {
        var pet = newborn()
        pet.fullness = 3  // −4/h: empty in 45 minutes, and empty food makes it sick
        XCTAssertTrue(pet.alerts.contains(.sickSoon))
        XCTAssertTrue(pet.alerts.contains(.hungry))
        pet.fullness = 10  // 2.5 hours away: too early to warn
        XCTAssertFalse(pet.alerts.contains(.sickSoon))
    }

    func testCriticalWhenSickAndWeak() {
        var pet = newborn()
        pet.sick = true; pet.health = 50
        XCTAssertEqual(pet.alerts.intersection([.sick, .critical, .sickSoon]), [.sick])
        pet.health = 20
        XCTAssertTrue(pet.alerts.contains(.critical))
        let left = pet.minutesUntil(within: 72 * 60) { $0.dead }
        XCTAssertNotNil(left)
        XCTAssert((5 * 60...14 * 60).contains(left!), "dies in \(left!) min")  // 20 hp at 1.5–3.5 hp/h
    }

    func testDeadPetOnlySaysDead() {
        var pet = newborn()
        pet.fullness = 0; pet.diedAt = t0
        XCTAssertEqual(pet.alerts, [.dead])
        XCTAssertEqual(pet.forecast(within: 600), [:])
    }

    func testForecastMatchesTheRules() {
        let pet = newborn()
        let f = pet.forecast(within: 72 * 60)
        // fullness 80 → 25 at −4/h: 13.75 h
        XCTAssertEqual(Double(f[.hungry]!) / 60, 13.75, accuracy: 0.05)
        XCTAssertNotNil(f[.sick]); XCTAssertNotNil(f[.dead])
        XCTAssertEqual(f[.sickSoon], f[.sick]! - Pet.sickWarningMinutes)
        XCTAssertLessThan(f[.sick]!, f[.critical]!)
        XCTAssertLessThan(f[.critical]!, f[.dead]!)
        // the forecast is what really happens to a pet left alone
        XCTAssertTrue(pet.projected(minutes: f[.sick]!).sick)
        XCTAssertFalse(pet.projected(minutes: f[.sick]! - 1).sick)
    }

    func testForecastSkipsWhatIsAlreadyOn() {
        var pet = newborn()
        pet.fullness = 10
        XCTAssertNil(pet.forecast(within: 600)[.hungry])
    }

    func testRepeatsGetCloserThenStop() {
        XCTAssertEqual((1...4).map { Pet.repeatDelay(alert: .hungry, sent: $0) }, [60, 30, 15, nil])
        XCTAssertEqual((1...5).map { Pet.repeatDelay(alert: .critical, sent: $0) }, [30, 15, 15, 15, 15])
        XCTAssertNil(Pet.repeatDelay(alert: .sickSoon, sent: 1))
        XCTAssertNil(Pet.repeatDelay(alert: .dead, sent: 1))
    }
}
