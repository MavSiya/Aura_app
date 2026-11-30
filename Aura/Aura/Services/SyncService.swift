import Foundation
import Observation

/// Keeps the local cache and the server in step.
///
/// One sync = **push → pull → forecast** (SERVER_DESIGN.md §9):
/// 1. push the outbox: pending deletes, then custom triggers, episodes and
///    diary days marked `needsSync` (all idempotent `PUT`/`DELETE`/`POST`);
/// 2. pull `GET /v1/diary?since_seq=` and apply it — tombstones delete,
///    local edits that haven't been pushed yet are kept;
/// 3. refresh the forecast.
///
/// Runs on launch, when the app comes to the foreground, after every save
/// and when the network comes back.
@MainActor
@Observable
final class SyncService {
    /// A push that lost last-write-wins: the server kept a newer copy and the
    /// app now shows that one. Shown as a dismissible banner.
    struct Conflict: Identifiable, Equatable {
        let id = UUID()
        let dayKeys: Set<String>
        let message: String
    }

    private(set) var isSyncing = false
    private(set) var lastConflict: Conflict?
    private(set) var lastSyncedAt: Date?
    private(set) var lastError: APIError?

    @ObservationIgnored private let api: APIClient
    @ObservationIgnored private let store: LocalStore
    @ObservationIgnored private let session: UserSession
    @ObservationIgnored private let forecast: ForecastService
    @ObservationIgnored private var needsAnotherPass = false

    init(api: APIClient, store: LocalStore, session: UserSession, forecast: ForecastService) {
        self.api = api
        self.store = store
        self.session = session
        self.forecast = forecast
    }

    var isOffline: Bool { lastError == .offline }

    func dismissConflict() {
        lastConflict = nil
    }

    /// Fire-and-forget helper for views and ViewModels.
    func requestSync() {
        Task { await sync() }
    }

    func sync() async {
        guard let userID = session.userID else { return }
        // A save during a running sync schedules one more pass afterwards.
        guard !isSyncing else {
            needsAnotherPass = true
            return
        }
        isSyncing = true
        defer { isSyncing = false }

        repeat {
            needsAnotherPass = false
            do {
                store.ensureBuiltInTriggers()
                store.reconcileMigraineDays()
                store.save()
                try await push()
                try await pull(userID: userID)
                lastError = nil
                lastSyncedAt = .now
            } catch let error as APIError {
                lastError = error
            } catch {
                lastError = .offline
            }
        } while needsAnotherPass && lastError == nil

        await forecast.refresh()
    }

    // MARK: Push

    private func push() async throws {
        var conflictDays: Set<String> = []
        var episodeConflict = false
        defer { reportConflicts(days: conflictDays, episode: episodeConflict) }

        for deletion in store.pendingDeletions() {
            do {
                switch deletion.kind {
                case .diary: try await api.deleteDiary(date: deletion.key)
                case .episode: try await api.deleteEpisode(id: deletion.key)
                case nil: break
                }
            } catch let error as APIError where error.status == 404 {
                // Already gone on the server — that's what we wanted.
            }
            store.context.delete(deletion)
        }
        store.save()

        for trigger in store.customTriggers(includeBuiltIn: true) where trigger.needsSync {
            try await pushTrigger(trigger)
        }
        store.save()

        for episode in store.episodes() where episode.needsSync {
            let pushedVersion = episode.updatedAt
            let stored = try await rejectingClientErrors {
                try await api.putEpisode(id: episode.uuid, episode.request)
            }
            // Last write wins: a newer server copy comes back instead of ours.
            if let stored, stored.applied == false || Self.isNewer(stored.clientUpdatedAt, than: pushedVersion) {
                episode.apply(stored, context: store.context)
                episodeConflict = true
            }
            episode.needsSync = false
        }
        store.save()

        let covered = EpisodeDayResolver.coveredDays(store.episodes())
        for checkIn in store.checkIns() where checkIn.needsSync {
            let pushedVersion = checkIn.updatedAt
            let stored = try await rejectingClientErrors {
                try await api.putDiary(date: checkIn.dayKey, checkIn.request)
            }
            // Edited again while the request was in flight? Keep it dirty.
            guard checkIn.updatedAt == pushedVersion else { continue }
            // Last write wins: a newer server copy comes back instead of ours.
            if let stored, stored.applied == false || Self.isNewer(stored.clientUpdatedAt, than: pushedVersion) {
                checkIn.apply(stored, coveredDays: covered, context: store.context)
                conflictDays.insert(checkIn.dayKey)
            }
            checkIn.needsSync = false
        }
        store.save()
    }

    private func reportConflicts(days: Set<String>, episode: Bool) {
        guard !days.isEmpty || episode else { return }
        let message = if days.count == 1, let day = days.first {
            day == LocalDay.todayKey
                ? "Today was changed on another device; showing the newer version."
                : "\(LocalDay.shortLabel(for: day)) was changed on another device; showing the newer version."
        } else if !days.isEmpty {
            "\(days.count) days were changed on another device; showing the newer versions."
        } else {
            "An episode was changed on another device; showing the newer version."
        }
        lastConflict = Conflict(dayKeys: days, message: message)
    }

    private func pushTrigger(_ trigger: CustomTrigger) async throws {
        if trigger.existsOnServer {
            try await rejectingClientErrors {
                try await api.updateTrigger(id: trigger.triggerID, trigger.updateRequest)
            }
        } else {
            do {
                let created = try await api.createTrigger(trigger.createRequest)
                // Use the ID the server stored (it should echo ours).
                trigger.triggerID = created.id
            } catch let error as APIError where error.status == 409 {
                // Already exists (e.g. "dehydration" created on another device).
            } catch let error as APIError where error.isClientError {
                // Rejected (limit reached, bad name…): it doesn't exist on the
                // server, so don't PATCH it later. Stop retrying until edited.
                lastError = error
                trigger.needsSync = false
                return
            }
        }
        trigger.existsOnServer = true
        trigger.needsSync = false
    }

    /// A 4xx means the server rejected this item; retrying it on every sync
    /// would block the rest of the outbox, so we record the error and move on.
    /// Returns the server's response, or nil when the item was rejected.
    @discardableResult
    private func rejectingClientErrors<T>(_ work: () async throws -> T) async throws -> T? {
        do {
            return try await work()
        } catch let error as APIError where error.isClientError {
            lastError = error
            return nil
        }
    }

    /// True when the server kept a copy edited later than the one we pushed.
    /// Our timestamp is sent with whole seconds, so compare at that precision.
    private static func isNewer(_ serverStamp: String?, than pushed: Date) -> Bool {
        guard let serverStamp, let server = APITimestamp.date(from: serverStamp),
              let sent = APITimestamp.date(from: APITimestamp.string(from: pushed)) else { return false }
        return server > sent
    }

    // MARK: Pull

    private func pull(userID: String) async throws {
        let response = try await api.pullDiary(sinceSeq: SyncCursor.latestSeq(for: userID))

        for dto in response.triggers {
            let trigger = store.customTrigger(id: dto.id) ?? {
                let new = CustomTrigger(
                    triggerID: dto.id,
                    name: dto.name,
                    isBuiltIn: dto.id == BuiltInTrigger.dehydrationID
                )
                store.context.insert(new)
                return new
            }()
            if !trigger.needsSync { trigger.apply(dto) }
        }

        for dto in response.episodes {
            guard let uuid = UUID(uuidString: dto.id) else { continue }
            let existing = store.episode(uuid: uuid)
            if dto.deleted == true {
                if let existing, !existing.needsSync { store.context.delete(existing) }
                continue
            }
            if let existing, existing.needsSync { continue }
            let episode = existing ?? {
                let new = MigraineEpisode(uuid: uuid)
                store.context.insert(new)
                return new
            }()
            episode.apply(dto, context: store.context)
        }

        // Episodes first, so days they cover aren't mistaken for "reported".
        let covered = EpisodeDayResolver.coveredDays(store.episodes())
        for dto in response.entries {
            let existing = store.checkIn(for: dto.date)
            if let existing, existing.needsSync { continue }
            if dto.deleted == true {
                if let existing { store.context.delete(existing) }
                continue
            }
            let checkIn = existing ?? store.checkInOrCreate(for: dto.date)
            checkIn.apply(dto, coveredDays: covered, context: store.context)
        }

        SyncCursor.set(response.latestSeq, for: userID)
        store.save()
    }
}
