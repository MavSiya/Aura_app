import XCTest
@testable import Aura

final class TriggerMapperTests: XCTestCase {

    func testEmptyInputGivesNoValues() {
        let output = TriggerMapper.map(TriggerMapper.Input())
        XCTAssertTrue(output.triggers.isEmpty, "Nothing entered must stay unknown, never 0")
        XCTAssertTrue(output.sources.isEmpty)
    }

    func testSleepThresholds() {
        let short = TriggerMapper.map(TriggerMapper.Input(sleepHours: 5.5)).triggers
        XCTAssertEqual(short["sleep_deprivation"], 1)
        XCTAssertEqual(short["oversleep"], 0)

        let normal = TriggerMapper.map(TriggerMapper.Input(sleepHours: 6)).triggers
        XCTAssertEqual(normal["sleep_deprivation"], 0)
        XCTAssertEqual(normal["oversleep"], 0)

        let long = TriggerMapper.map(TriggerMapper.Input(sleepHours: 9.5)).triggers
        XCTAssertEqual(long["sleep_deprivation"], 0)
        XCTAssertEqual(long["oversleep"], 1)
    }

    func testStressCaffeineAndSmoking() {
        let tense = TriggerMapper.map(TriggerMapper.Input(stress: .tense, caffeineCups: 3, nicotine: false)).triggers
        XCTAssertEqual(tense["stress"], 1)
        XCTAssertEqual(tense["caffeine"], 1)
        XCTAssertEqual(tense["smoking"], 0)

        let calm = TriggerMapper.map(TriggerMapper.Input(stress: .neutral, caffeineCups: 2)).triggers
        XCTAssertEqual(calm["stress"], 0)
        XCTAssertEqual(calm["caffeine"], 0)
        XCTAssertNil(calm["smoking"])
    }

    func testFoodChipsOnlySayYes() {
        let none = TriggerMapper.map(TriggerMapper.Input(foods: ["Citrus"])).triggers
        XCTAssertNil(none["cheese_chocolate"], "Not selecting a food chip is not a 'no'")
        XCTAssertNil(none["alcohol"])

        let some = TriggerMapper.map(TriggerMapper.Input(foods: ["Chocolate", "Wine"])).triggers
        XCTAssertEqual(some["cheese_chocolate"], 1)
        XCTAssertEqual(some["alcohol"], 1)
    }

    func testActivityAndCycle() {
        XCTAssertEqual(TriggerMapper.map(TriggerMapper.Input(activity: .intense)).triggers["exercise"], 1)
        XCTAssertEqual(TriggerMapper.map(TriggerMapper.Input(activity: .light)).triggers["exercise"], 0)
        XCTAssertNil(TriggerMapper.map(TriggerMapper.Input(activity: .moderate)).triggers["exercise"])

        XCTAssertEqual(TriggerMapper.map(TriggerMapper.Input(cyclePhase: .pms)).triggers["hormonal_change"], 1)
        XCTAssertEqual(TriggerMapper.map(TriggerMapper.Input(cyclePhase: .luteal)).triggers["hormonal_change"], 0)
    }

    func testDehydrationNeedsTriggerID() {
        XCTAssertNil(TriggerMapper.map(TriggerMapper.Input(waterCups: 2)).triggers["dehydration"])

        var input = TriggerMapper.Input(waterCups: 2)
        input.dehydrationTriggerID = "dehydration"
        XCTAssertEqual(TriggerMapper.map(input).triggers["dehydration"], 1)
        input.waterCups = 6
        XCTAssertEqual(TriggerMapper.map(input).triggers["dehydration"], 0)
    }

    func testExplicitAnswerOverridesDerivedValue() {
        var input = TriggerMapper.Input(sleepHours: 4)
        input.explicit[.sleepDeprivation] = false
        let output = TriggerMapper.map(input)
        XCTAssertEqual(output.triggers["sleep_deprivation"], 0)
        XCTAssertEqual(output.sources["sleep_deprivation"], TriggerSource.manual.rawValue)
        XCTAssertEqual(output.sources["oversleep"], TriggerSource.derived.rawValue)
    }

    func testWeatherSourceIsRecorded() {
        var input = TriggerMapper.Input()
        input.explicit[.weatherChange] = true
        input.weatherSource = .autoConfirmed
        let output = TriggerMapper.map(input)
        XCTAssertEqual(output.triggers["weather_change"], 1)
        XCTAssertEqual(output.sources["weather_change"], "auto_confirmed")

        input.explicit[.weatherChange] = nil
        XCTAssertNil(TriggerMapper.map(input).triggers["weather_change"], "A suggestion alone is not an answer")
    }

    func testCustomTriggersAreManual() {
        var input = TriggerMapper.Input()
        input.custom = ["bright-lights-1a2b": true]
        let output = TriggerMapper.map(input)
        XCTAssertEqual(output.triggers["bright-lights-1a2b"], 1)
        XCTAssertEqual(output.sources["bright-lights-1a2b"], "manual")
    }

    func testOnlyKnownIDsAreProduced() {
        var input = TriggerMapper.Input(sleepHours: 7, stress: .calm, caffeineCups: 1)
        input.explicit = Dictionary(uniqueKeysWithValues: StandardTrigger.allCases.map { ($0, false) })
        let ids = Set(TriggerMapper.map(input).triggers.keys)
        XCTAssertEqual(ids, StandardTrigger.allIDs)
    }
}
