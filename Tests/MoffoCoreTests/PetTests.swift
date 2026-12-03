import XCTest
@testable import MoffoCore

final class PetTests: XCTestCase {
    override func setUp() { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; Pet.calendar = c }
    let t0 = Date(timeIntervalSince1970: 0)
    func hours(_ h: Double) -> Date { t0.addingTimeInterval(h * 3600) }

    func newborn() -> Pet {
        var pet = Pet(now: t0)
        for _ in 0..<Pet.tapsToHatch { pet.tapEgg(now: t0) }
        return pet
    }

    func testEggHatchesOnlyWhenTapped() {
        var pet = Pet(now: t0)
        pet.advance(to: hours(24))
        XCTAssertEqual(pet.stage, .egg)
        for _ in 0..<Pet.tapsToHatch - 1 { pet.tapEgg(now: hours(24)) }
        XCTAssertFalse(pet.hatched)
        pet.tapEgg(now: hours(24))
        XCTAssertEqual(pet.stage, .baby)
        XCTAssertEqual(pet.age, 0)
        XCTAssertEqual(pet.fullness, 80)  // nothing decayed while it was an egg
    }

    /// Starts an activity and lets it run to the end.
    func run(_ a: Activity, on pet: inout Pet) {
        pet.start(a, now: pet.lastUpdate)
        pet.advance(to: pet.lastUpdate.addingTimeInterval(((a.cost?.minutes ?? 0) + 1) * 60))
    }

    func testIgnoredPetDiesInAboutTwoDays() {
        var pet = newborn()
        pet.advance(to: hours(24 * 10))
        let lived = pet.diedAt!.timeIntervalSince(t0) / 3600
        XCTAssert((36...72).contains(lived), "lived \(lived)h")
    }

    func testCaredPetSurvivesAWeek() {
        var pet = newborn()
        for i in 1...(7 * 4) {  // every 6 hours
            pet.advance(to: hours(Double(i) * 6))
            if pet.activity == .sleeping { pet.toggleSleep() }
            for a: Activity in [.eating, .bathing, .playing, .healing] { run(a, on: &pet) }
            if pet.energy < 50 { pet.toggleSleep() }
        }
        XCTAssertFalse(pet.dead)
        XCTAssertFalse(pet.sick)
        XCTAssertGreaterThan(pet.happiness, 40)
        XCTAssertEqual(pet.stage, .adult)
        XCTAssertNotEqual(pet.form, .grumpy, "care \(pet.care)")
    }

    func testIgnoredPetGrowsUpGrumpy() {
        var pet = newborn()
        for i in 1...(4 * 24) {  // only fed, healed and put to bed: survives, but unhappy
            pet.advance(to: hours(Double(i)))
            if pet.activity == .idle { pet.start(pet.sick ? .healing : .eating, now: pet.lastUpdate) }
            if pet.energy < 20 { pet.activity = .sleeping }
        }
        XCTAssertFalse(pet.dead)
        XCTAssertEqual(pet.form, .grumpy, "care \(pet.care)")
    }

    func testWeekendAwaySurvives() {
        var pet = newborn()
        pet.advance(to: hours(1))
        pet.catchUp(to: hours(1 + 60))  // Mac off from Friday evening to Monday morning
        XCTAssertFalse(pet.dead)
        XCTAssertEqual(pet.lastUpdate.timeIntervalSince(hours(61)), 0, accuracy: 60)
    }

    func testActivitiesCostEnergyAndPayOffOnlyAtTheEnd() {
        var pet = newborn()
        pet.advance(to: hours(0.1))
        let before = pet
        pet.start(.eating, now: pet.lastUpdate)
        XCTAssertEqual(pet.energy, before.energy - 2)
        XCTAssertEqual(pet.fullness, before.fullness)  // not fed yet
        XCTAssertFalse(pet.canStart(.playing))         // busy
        run(.idle, on: &pet)
        XCTAssertEqual(pet.activity, .idle)
        XCTAssertGreaterThan(pet.fullness, before.fullness + 20)
        XCTAssertLessThan(pet.fun, before.fun)         // other stats kept dropping
    }

    func testStudyGivesAFact() {
        var pet = newborn()
        pet.advance(to: hours(0.1))
        pet.start(.studying, now: pet.lastUpdate)
        XCTAssertEqual(pet.activityProgress(now: pet.lastUpdate.addingTimeInterval(90))!, 0.5, accuracy: 0.01)
        pet.advance(to: hours(0.2))
        XCTAssertNil(pet.activityProgress(now: hours(0.2)))
        XCTAssertTrue(pet.factUnread)
        XCTAssertNotNil(pet.lastFact)
    }

    func testActivityEndsOnTimeBetweenSteps() {
        var pet = newborn()
        pet.advance(to: hours(0.1))
        let start = pet.lastUpdate.addingTimeInterval(50)  // mid-minute, like a real click
        pet.start(.bathing, now: start)
        pet.advance(to: start.addingTimeInterval(59))
        XCTAssertEqual(pet.activity, .bathing)
        pet.advance(to: start.addingTimeInterval(60))
        XCTAssertEqual(pet.activity, .idle)
        XCTAssertEqual(pet.hygiene, 100)  // 80 + 45×0.88, capped
    }

    func testNeglectTakesSeveralActionsToFix() {
        var pet = newborn()
        pet.advance(to: hours(0.1))
        pet.fullness = 5
        run(.eating, on: &pet)
        XCTAssertLessThan(pet.fullness, 20)  // a starving Moffo can't eat much at once
        for _ in 0..<4 { run(.eating, on: &pet) }
        XCTAssertGreaterThan(pet.fullness, 75)
        XCTAssertGreaterThan(pet.gain(.eating), 20)  // and meals get bigger as it recovers
    }

    func testMedicineDoesNotStickWhilePoopsRemain() {
        var pet = newborn()
        pet.advance(to: hours(0.1))
        pet.poops = 4
        pet.advance(to: hours(0.2))
        XCTAssertTrue(pet.sick)
        XCTAssertEqual(pet.sickCauses, ["poops"])
        run(.healing, on: &pet)
        pet.advance(to: pet.lastUpdate.addingTimeInterval(120))
        XCTAssertTrue(pet.sick)  // still 4 poops: sick again
        run(.bathing, on: &pet)
        run(.healing, on: &pet)
        XCTAssertFalse(pet.sick)
        XCTAssertEqual(pet.sickCauses, [])
    }

    func testTooTiredToPlay() {
        var pet = newborn()
        pet.advance(to: hours(0.1))
        pet.energy = 5
        XCTAssertFalse(pet.canStart(.playing))
        XCTAssertTrue(pet.canStart(.eating))
    }
}
