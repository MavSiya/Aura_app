import XCTest
@testable import Aura

final class CheckInAndForecastTests: XCTestCase {

    // MARK: Chip cycle

    func testCycleWithoutDerivedValueIsUnknownYesNo() {
        XCTAssertEqual(TriState.nextAnswer(explicit: nil, derived: nil), true)
        XCTAssertEqual(TriState.nextAnswer(explicit: true, derived: nil), false)
        XCTAssertNil(TriState.nextAnswer(explicit: false, derived: nil))
    }

    func testDerivedNoCanBeSetToYes() {
        // e.g. 7 h sleep derives "no sleep deprivation"; the user taps it.
        XCTAssertEqual(TriState.nextAnswer(explicit: nil, derived: false), true)
        // Tapping again goes back to the derived No.
        XCTAssertNil(TriState.nextAnswer(explicit: true, derived: false))
    }

    func testDerivedYesCanBeSetToNo() {
        XCTAssertEqual(TriState.nextAnswer(explicit: nil, derived: true), false)
        XCTAssertNil(TriState.nextAnswer(explicit: false, derived: true))
    }

    func testEveryTapChangesTheShownValue() {
        for derived: Bool? in [nil, true, false] {
            var explicit: Bool?
            for _ in 0..<6 {
                let before = explicit ?? derived
                explicit = TriState.nextAnswer(explicit: explicit, derived: derived)
                XCTAssertNotEqual(before, explicit ?? derived, "derived \(String(describing: derived))")
            }
        }
    }

    // MARK: Track form covers the model

    func testTrackFormAsksEveryModelTriggerExactlyOnce() {
        let all = TrackViewModel.Section.allCases.flatMap(\.triggers)
        XCTAssertEqual(all.count, 18)
        XCTAssertEqual(Set(all), Set(StandardTrigger.allCases))
        XCTAssertFalse(TrackViewModel.Section.allCases.flatMap(\.chipTriggers).contains(.weatherChange))
    }

    func testActivityAndCyclePhaseRestoreCaseInsensitively() {
        XCTAssertEqual(ActivityLevel(lenient: "light"), .light)
        XCTAssertEqual(ActivityLevel(lenient: "INTENSE"), .intense)
        XCTAssertNil(ActivityLevel(lenient: "sprint"))
        XCTAssertEqual(CyclePhase(lenient: "luteal phase"), .luteal)
    }

    // MARK: DTOs

    func testPutResponseDecodesAppliedFlag() throws {
        let json = """
        {"date":"2026-11-29","migraine":0,"triggers":{"stress":1},"sources":{},"raw":{"sleep_hours":7.5,"stress_level":3},
         "client_updated_at":"2026-11-29T21:00:00Z","server_updated_at":"2026-11-29T21:00:00Z","seq":3,"deleted":false,"applied":false}
        """
        let entry = try JSONDecoder().decode(DiaryEntryDTO.self, from: Data(json.utf8))
        XCTAssertEqual(entry.applied, false)
        XCTAssertEqual(entry.raw?.sleepHours, 7.5)
        XCTAssertEqual(entry.raw?.stressLevel, 3)

        let old = try JSONDecoder().decode(EpisodeDTO.self, from: Data(#"{"id":"x","started_at":"2026-11-29T08:00:00Z"}"#.utf8))
        XCTAssertNil(old.applied, "older servers don't send it")
    }

    private func forecast(numeric: String?) throws -> ForecastDTO {
        let extra = numeric.map { #","numeric_personalization":\#($0)"# } ?? ""
        let json = """
        {"as_of_date":"2026-11-29","mode":"current","days":[{"date":"2026-11-30","probability":0.1,"base_probability":0.07,"band":"moderate"}],
         "explanations":[{"trigger":"sleep_hours","direction":"lowers","strength":"medium"}],"custom_triggers":[]\(extra)}
        """
        return try JSONDecoder().decode(ForecastDTO.self, from: Data(json.utf8))
    }

    func testForecastDecodesNumericPersonalization() throws {
        let decoded = try forecast(numeric: """
        [{"id":"sleep_hours","label":"Sleep hours","status":"active","known_days":45,"needed_days":30,"events":6,"non_events":39,
          "needed_events":4,"direction":"lowers","strength":"medium"},
         {"id":"stress_level","label":"Stress level","status":"learning","known_days":12,"needed_days":30,"events":2,"non_events":10,
          "needed_events":4,"direction":null,"strength":null},
         {"id":"future_input","status":"something_new"}]
        """)
        let items = try XCTUnwrap(decoded.numericPersonalization)
        XCTAssertEqual(items.map(\.status), [.active, .learning, .unknown])
        XCTAssertEqual(decoded.personalization(.sleepHours)?.direction, .lowers)
        XCTAssertEqual(decoded.explanations.first?.displayName, "Sleep hours")

        XCTAssertEqual(InsightsViewModel.personalizationDetail(items[0]), "Active · more sleep than usual lowers your risk")
        XCTAssertEqual(InsightsViewModel.personalizationDetail(items[1]), "Learning · 12/30 days, 2/4 migraine days")
        XCTAssertEqual(InsightsViewModel.personalizationProgress(items[1]), 0.4, accuracy: 1e-9)
    }

    func testForecastWithoutNumericPersonalizationStillDecodes() throws {
        XCTAssertNil(try forecast(numeric: nil).numericPersonalization)
    }
}
