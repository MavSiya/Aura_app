import Foundation

/// Decides the daily `migraine` value the model sees:
///
/// - **1** if any episode overlaps that local date (an ongoing episode
///   overlaps every day through today), or the server already reported one;
/// - **0** if the user answered "No migraine today";
/// - **unknown** (`nil`) otherwise.
enum EpisodeDayResolver {

    /// All day keys covered by at least one episode.
    static func coveredDays(_ episodes: [MigraineEpisode]) -> Set<String> {
        Set(episodes.flatMap(\.dayKeys))
    }

    static func migraineValue(
        dayKey: String,
        coveredDays: Set<String>,
        confirmedNone: Bool,
        reportedByServer: Bool
    ) -> Int? {
        if coveredDays.contains(dayKey) || reportedByServer { return 1 }
        if confirmedNone { return 0 }
        return nil
    }
}
