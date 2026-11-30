import SwiftData
import XCTest
@testable import Aura

/// Cheese and chocolate are answered separately; the model still gets the
/// combined `cheese_chocolate` (either Yes → 1, both No → 0, else unknown).
@MainActor
final class FoodItemSplitTests: XCTestCase {
    private var container: ModelContainer!

    override func setUp() async throws {
        let schema = Schema([MigraineEpisode.self, MedicationDose.self, DailyCheckIn.self])
        container = try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    override func tearDown() async throws {
        container = nil
    }

    private func combined(_ items: [FoodItem: Bool]) -> Int? {
        TriggerMapper.map(TriggerMapper.Input(foodItems: items)).triggers["cheese_chocolate"]
    }

    func testEitherYesGivesOne() {
        XCTAssertEqual(combined([.cheese: true]), 1)
        XCTAssertEqual(combined([.chocolate: true, .cheese: false]), 1)
        XCTAssertEqual(combined([.cheese: true, .chocolate: true]), 1)
    }

    func testOnlyBothNoGivesZero() {
        XCTAssertEqual(combined([.cheese: false, .chocolate: false]), 0)
        XCTAssertNil(combined([.cheese: false]), "One No and one unanswered is not a No")
        XCTAssertNil(combined([:]))
    }

    func testLegacyCombinedAnswerFillsBothFoods() {
        let yes = DailyCheckIn(dayKey: "2026-11-20")
        container.mainContext.insert(yes)
        yes.explicitTriggers = ["cheese_chocolate": true]
        XCTAssertEqual(yes.foodItems, [.cheese: true, .chocolate: true])
        XCTAssertEqual(TriggerMapper.map(yes.mapperInput).triggers["cheese_chocolate"], 1)

        let no = DailyCheckIn(dayKey: "2026-11-21")
        container.mainContext.insert(no)
        no.explicitTriggers = ["cheese_chocolate": false]
        XCTAssertEqual(no.foodItems, [.cheese: false, .chocolate: false])
        XCTAssertEqual(TriggerMapper.map(no.mapperInput).triggers["cheese_chocolate"], 0)
    }

    func testNewAnswersReplaceTheLegacyValue() {
        let checkIn = DailyCheckIn(dayKey: "2026-11-22")
        container.mainContext.insert(checkIn)
        checkIn.explicitTriggers = ["cheese_chocolate": true]
        checkIn.foodItems = [.cheese: false, .chocolate: false]
        XCTAssertEqual(TriggerMapper.map(checkIn.mapperInput).triggers["cheese_chocolate"], 0)
    }

    func testServerEntryWithoutFoodItemsUsesCombinedValueForBoth() throws {
        let json = """
        {"date":"2026-11-23","migraine":0,"triggers":{"cheese_chocolate":1},"sources":{},"raw":null,
         "client_updated_at":"2026-11-23T21:00:00Z","server_updated_at":"2026-11-23T21:00:00Z","seq":1,"deleted":false}
        """
        let entry = try JSONDecoder().decode(DiaryEntryDTO.self, from: Data(json.utf8))
        let checkIn = DailyCheckIn(dayKey: "2026-11-23")
        container.mainContext.insert(checkIn)
        checkIn.apply(entry, coveredDays: [], context: container.mainContext)
        XCTAssertEqual(checkIn.foodItems, [.cheese: true, .chocolate: true])
    }

    func testServerEntryWithFoodItemsKeepsThem() throws {
        let json = """
        {"date":"2026-11-24","migraine":0,"triggers":{"cheese_chocolate":1},"sources":{},
         "raw":{"explicit_triggers":{"cheese_chocolate":true},"food_items":{"cheese":true,"chocolate":false}},
         "client_updated_at":"2026-11-24T21:00:00Z","server_updated_at":"2026-11-24T21:00:00Z","seq":1,"deleted":false}
        """
        let entry = try JSONDecoder().decode(DiaryEntryDTO.self, from: Data(json.utf8))
        let checkIn = DailyCheckIn(dayKey: "2026-11-24")
        container.mainContext.insert(checkIn)
        checkIn.apply(entry, coveredDays: [], context: container.mainContext)
        XCTAssertEqual(checkIn.foodItems, [.cheese: true, .chocolate: false])
        XCTAssertNil(checkIn.explicitTriggers["cheese_chocolate"])
        XCTAssertEqual(TriggerMapper.map(checkIn.mapperInput).triggers["cheese_chocolate"], 1)
    }

    func testFoodItemsAreAssociatedSeparately() {
        let checkIn = DailyCheckIn(dayKey: "2026-11-25")
        container.mainContext.insert(checkIn)
        checkIn.modelTriggers = ["cheese_chocolate": 1, "stress": 0]
        checkIn.foodItems = [.cheese: true, .chocolate: false]
        let day = AssociationCalculator.Day(checkIn)
        XCTAssertEqual(day.triggers["cheese"], 1)
        XCTAssertEqual(day.triggers["chocolate"], 0)
        XCTAssertNil(day.triggers["cheese_chocolate"])
    }

    func testOutcomeMarking() {
        XCTAssertEqual(InsightsViewModel.outcome(band: .high, migraine: 1), .hit)
        XCTAssertEqual(InsightsViewModel.outcome(band: .moderate, migraine: 1), .miss)
        XCTAssertEqual(InsightsViewModel.outcome(band: .high, migraine: 0), .falseAlarm)
        XCTAssertNil(InsightsViewModel.outcome(band: .low, migraine: 0))
        XCTAssertNil(InsightsViewModel.outcome(band: .high, migraine: nil))
    }
}
