import CoreLocation
import Foundation

/// Fetches the server's weather suggestion for a day and keeps the server's
/// coarse location up to date.
///
/// A suggestion is only a suggestion: `weather_change` stays unknown until
/// the user taps OK or picks an answer (SERVER_DESIGN.md §7).
@MainActor
final class WeatherService {
    private let api: APIClient
    private let location: LocationService

    private enum Keys {
        static let sentLatitude = "weather.sent_lat"
        static let sentLongitude = "weather.sent_lon"
    }

    init(api: APIClient, location: LocationService) {
        self.api = api
        self.location = location
    }

    /// Asks for location (once), sends it rounded to 0.1° if it changed,
    /// then returns the suggestion for `dayKey`.
    func suggestion(for dayKey: String) async throws -> WeatherSuggestionDTO {
        await updateServerLocationIfNeeded()
        return try await api.weatherSuggestion(date: dayKey)
    }

    private func updateServerLocationIfNeeded() async {
        guard let coordinate = await location.coarseLocation() else { return }
        let defaults = UserDefaults.standard
        let alreadySent = defaults.object(forKey: Keys.sentLatitude) != nil
            && defaults.double(forKey: Keys.sentLatitude) == coordinate.latitude
            && defaults.double(forKey: Keys.sentLongitude) == coordinate.longitude
        guard !alreadySent else { return }
        do {
            try await api.updateMe(UpdateMeRequest(latitude: coordinate.latitude, longitude: coordinate.longitude))
            defaults.set(coordinate.latitude, forKey: Keys.sentLatitude)
            defaults.set(coordinate.longitude, forKey: Keys.sentLongitude)
        } catch {
            // Not fatal: the card falls back to a manual answer.
        }
    }

    /// Clears the remembered location (after sign-out).
    static func forgetSentLocation() {
        UserDefaults.standard.removeObject(forKey: Keys.sentLatitude)
        UserDefaults.standard.removeObject(forKey: Keys.sentLongitude)
    }

    /// "Pressure −7 hPa, temp −9 °C vs yesterday".
    static func evidenceText(_ evidence: WeatherSuggestionDTO.Evidence?) -> String? {
        guard let evidence else { return nil }
        var parts: [String] = []
        if let pressure = evidence.pressureDeltaHpa {
            parts.append("Pressure \(signed(pressure)) hPa")
        }
        if let temperature = evidence.tempDeltaC {
            parts.append("temp \(signed(temperature)) °C")
        }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: ", ") + " vs yesterday"
    }

    private static func signed(_ value: Double) -> String {
        let rounded = Int(value.rounded())
        return rounded > 0 ? "+\(rounded)" : rounded < 0 ? "−\(abs(rounded))" : "0"
    }
}

/// One-shot "When In Use" location, rounded to 0.1° (about 11 km) on the
/// device before it ever leaves it.
@MainActor
final class LocationService {
    struct Coordinate: Sendable, Equatable {
        let latitude: Double
        let longitude: Double
    }

    func coarseLocation(timeout: Duration = .seconds(8)) async -> Coordinate? {
        return await withTaskGroup(of: Coordinate?.self) { group in
            group.addTask { await Self.firstLocation() }
            group.addTask {
                try? await Task.sleep(for: timeout)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    private nonisolated static func firstLocation() async -> Coordinate? {
        // Holding a service session shows the When-In-Use prompt if needed.
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        do {
            for try await update in CLLocationUpdate.liveUpdates() {
                if update.authorizationDenied || update.authorizationDeniedGlobally { return nil }
                if let location = update.location {
                    return Coordinate(
                        latitude: (location.coordinate.latitude * 10).rounded() / 10,
                        longitude: (location.coordinate.longitude * 10).rounded() / 10
                    )
                }
            }
        } catch {
            return nil
        }
        return nil
    }
}
