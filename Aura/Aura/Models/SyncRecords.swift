import Foundation
import SwiftData

/// The last forecast (or history) the server returned, stored as raw JSON so
/// the app can show it offline. The app never computes a risk locally.
@Model
final class ForecastSnapshot {
    /// `"forecast"` or `"history"`.
    @Attribute(.unique) var kind: String
    var asOfDate: String
    var payload: Data
    var fetchedAt: Date

    init(kind: String, asOfDate: String, payload: Data, fetchedAt: Date = .now) {
        self.kind = kind
        self.asOfDate = asOfDate
        self.payload = payload
        self.fetchedAt = fetchedAt
    }
}

/// A delete that still has to reach the server (the outbox for `DELETE` calls).
@Model
final class PendingDeletion {
    enum Kind: String {
        case diary, episode
    }

    var kindRaw: String
    /// Day key for diary entries, UUID string for episodes.
    var key: String
    var createdAt: Date

    init(kind: Kind, key: String) {
        self.kindRaw = kind.rawValue
        self.key = key
        self.createdAt = .now
    }

    var kind: Kind? { Kind(rawValue: kindRaw) }
}
