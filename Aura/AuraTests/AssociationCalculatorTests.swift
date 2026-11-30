import XCTest
@testable import Aura

final class AssociationCalculatorTests: XCTestCase {
    typealias Day = AssociationCalculator.Day

    func testNeedsThreeTriggerDays() {
        let days = [
            Day(triggers: ["stress": 1], migraine: 1),
            Day(triggers: ["stress": 1], migraine: 0),
            Day(triggers: ["stress": 0], migraine: 0)
        ]
        XCTAssertTrue(AssociationCalculator.associations(days).isEmpty)
    }

    func testCountsOnlyKnownDays() {
        let days = [
            Day(triggers: ["stress": 1], migraine: 1),
            Day(triggers: ["stress": 1], migraine: 1),
            Day(triggers: ["stress": 1], migraine: 0),
            Day(triggers: ["stress": 1], migraine: nil),
            Day(triggers: ["stress": 0], migraine: 1),
            Day(triggers: ["stress": 0], migraine: 0),
            Day(triggers: ["stress": 0], migraine: 0),
            Day(triggers: ["stress": 0], migraine: 0),
            Day(triggers: [:], migraine: 1)
        ]
        let result = AssociationCalculator.associations(days)
        XCTAssertEqual(result.count, 1)
        let stress = result[0]
        XCTAssertEqual(stress.presentDays, 3)
        XCTAssertEqual(stress.migraineDaysWhenPresent, 2)
        XCTAssertEqual(stress.percentWhenPresent, 67)
        XCTAssertEqual(stress.absentDays, 4)
        XCTAssertEqual(stress.ratio ?? 0, (2.0 / 3) / (1.0 / 4), accuracy: 0.0001)
    }
}
