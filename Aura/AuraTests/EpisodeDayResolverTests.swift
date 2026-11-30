import SwiftData
import XCTest
@testable import Aura

@MainActor
final class EpisodeDayResolverTests: XCTestCase {
    private var container: ModelContainer!

    override func setUp() async throws {
        let schema = Schema([MigraineEpisode.self, MedicationDose.self, DailyCheckIn.self])
        container = try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    override func tearDown() async throws {
        container = nil
    }

    private func date(_ key: String, hour: Int) -> Date {
        LocalDay.date(from: key)!.addingTimeInterval(TimeInterval(hour * 3600))
    }

    private func episode(from start: Date, to end: Date?) -> MigraineEpisode {
        let episode = MigraineEpisode(startedAt: start, endedAt: end)
        container.mainContext.insert(episode)
        return episode
    }

    func testEpisodeAcrossMidnightCoversBothDays() {
        let overnight = episode(from: date("2026-11-20", hour: 22), to: date("2026-11-21", hour: 3))
        let covered = EpisodeDayResolver.coveredDays([overnight])
        XCTAssertEqual(covered, ["2026-11-20", "2026-11-21"])
    }

    func testOngoingEpisodeCoversThroughToday() {
        let start = Calendar.current.date(byAdding: .day, value: -2, to: .now)!
        let ongoing = episode(from: start, to: nil)
        let covered = EpisodeDayResolver.coveredDays([ongoing])
        XCTAssertEqual(covered.count, 3)
        XCTAssertTrue(covered.contains(LocalDay.todayKey))
    }

    func testValueRules() {
        let covered: Set<String> = ["2026-11-20"]
        XCTAssertEqual(EpisodeDayResolver.migraineValue(
            dayKey: "2026-11-20", coveredDays: covered, confirmedNone: true, reportedByServer: false
        ), 1, "An episode wins over a 'No migraine' answer")
        XCTAssertEqual(EpisodeDayResolver.migraineValue(
            dayKey: "2026-11-22", coveredDays: covered, confirmedNone: false, reportedByServer: true
        ), 1)
        XCTAssertEqual(EpisodeDayResolver.migraineValue(
            dayKey: "2026-11-22", coveredDays: covered, confirmedNone: true, reportedByServer: false
        ), 0)
        XCTAssertNil(EpisodeDayResolver.migraineValue(
            dayKey: "2026-11-22", coveredDays: covered, confirmedNone: false, reportedByServer: false
        ), "No answer and no episode stays unknown")
    }

    func testEditingEpisodeShrinksCoveredDays() {
        let edited = episode(from: date("2026-11-20", hour: 10), to: date("2026-11-22", hour: 10))
        XCTAssertEqual(EpisodeDayResolver.coveredDays([edited]).count, 3)
        edited.endedAt = date("2026-11-20", hour: 18)
        XCTAssertEqual(EpisodeDayResolver.coveredDays([edited]), ["2026-11-20"])
    }
}
