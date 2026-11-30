import XCTest
@testable import Aura

/// Personal risk bands: the server sends the boundaries; older servers fall back to 10 % / 25 %.
final class PersonalBandsTests: XCTestCase {
    private func forecast(_ extra: String) throws -> ForecastDTO {
        let json = """
        {"as_of_date":"2026-11-29","mode":"current","days":[{"date":"2026-11-30","probability":0.3,"band":"moderate"}],
         "explanations":[],"custom_triggers":[]\(extra)}
        """
        return try JSONDecoder().decode(ForecastDTO.self, from: Data(json.utf8))
    }

    func testDecodesPersonalThresholds() throws {
        let f = try forecast("""
        ,"band_thresholds":{"low":0.164,"high":0.41,"status":"personal","usual_rate":0.2,"known_days":60,
         "events":20,"non_events":40,"needed_days":30,"needed_events":4}
        """)
        XCTAssertEqual(f.bands.highPercent, 41)
        XCTAssertEqual(f.bands.lowPercent, 16)
        XCTAssertTrue(f.bands.isPersonal)
        XCTAssertEqual(f.bands.summary, "High for you from 41%, Low below 16% · you usually have a migraine on 20% of days")
    }

    func testOlderServerUsesFixedBands() throws {
        let f = try forecast("")
        XCTAssertNil(f.bandThresholds)
        XCTAssertEqual(f.bands, .fixed)
        XCTAssertEqual(f.bands.summary, "High from 25%, Low below 10%")
    }

    func testLearningAndOffTexts() throws {
        let learning = try forecast("""
        ,"band_thresholds":{"low":0.1,"high":0.25,"status":"learning","usual_rate":0.07,"known_days":12,
         "events":2,"non_events":10,"needed_days":30,"needed_events":4}
        """)
        XCTAssertEqual(learning.bands.summary, "Standard bands (High from 25%) until your diary has 12/30 days, 2/4 migraine and 4/4 migraine-free days")
        let off = try forecast(#","band_thresholds":{"low":0.1,"high":0.25,"status":"off"}"#)
        XCTAssertFalse(off.bands.isPersonal)
        XCTAssertTrue(off.bands.summary.hasPrefix("Off"))
    }

    func testHistoryPointThresholdsWithFallback() throws {
        let json = """
        {"points":[{"date":"2026-11-28","probability":0.3,"band":"moderate","low_threshold":0.16,"high_threshold":0.41},
                   {"date":"2026-11-29","probability":0.3,"band":"high"}]}
        """
        let points = try JSONDecoder().decode(ForecastHistoryDTO.self, from: Data(json.utf8)).points
        XCTAssertEqual(points[0].highThreshold, 0.41)
        XCTAssertEqual(points[1].highThreshold, 0.25)
        XCTAssertEqual(points[1].lowThreshold, 0.10)
        let roundTrip = try JSONDecoder().decode(ForecastHistoryDTO.Point.self, from: JSONEncoder().encode(points[0]))
        XCTAssertEqual(roundTrip.highThreshold, 0.41)
    }

    func testProfileSendsToggle() throws {
        let dto = ProfileDTO(personalBands: false)
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(dto)) as? [String: Any]
        XCTAssertEqual(json?["personal_bands"] as? Bool, false)
    }

    /// Factor strength must not reuse the risk-band words (a green "↓ High" read as high risk).
    func testFactorWordingAvoidsBandNames() throws {
        let json = #"[{"trigger":"smoking","direction":"lowers","strength":"high"},{"trigger":"stress","direction":"raises","strength":"low"},{"trigger":"sleep_hours","direction":"raises","strength":"medium"}]"#
        let items = try JSONDecoder().decode([ForecastDTO.Explanation].self, from: Data(json.utf8))
        XCTAssertEqual(items.map(\.detail), [
            "Strongly lowers your estimated risk",
            "Slightly raises your estimated risk",
            "Sleep vs. your usual raises risk"
        ])
        XCTAssertEqual(items.map(\.strength.level), [3, 1, 2])
        XCTAssertEqual(items[0].tint, Theme.Palette.low)
        XCTAssertEqual(items[1].tint, Theme.Palette.high)
    }
}
