import Foundation

/// Thin async/await wrapper around `URLSession` for the Aura REST API.
///
/// One method per endpoint, so you can read the whole contract here.
/// Every call under `/v1` carries the `X-User-Id` header (mock auth).
/// Request and response bodies are never logged — they contain health data.
@MainActor
final class APIClient {
    private let session: UserSession
    private let urlSession: URLSession

    init(session: UserSession, urlSession: URLSession = .shared) {
        self.session = session
        self.urlSession = urlSession
    }

    // MARK: Users

    func createUser(displayName: String?) async throws -> CreateUserResponse {
        let body = CreateUserRequest(displayName: displayName, timezone: TimeZone.current.identifier)
        return try await send("POST", "/v1/users", body: body, authenticated: false)
    }

    func me() async throws -> MeResponse {
        try await send("GET", "/v1/me")
    }

    @discardableResult
    func updateMe(_ request: UpdateMeRequest) async throws -> MeResponse {
        try await send("PATCH", "/v1/me", body: request)
    }

    func deleteAccount() async throws {
        try await sendEmpty("DELETE", "/v1/account")
    }

    // MARK: Diary

    @discardableResult
    func putDiary(date: String, _ entry: DiaryEntryRequest) async throws -> DiaryEntryDTO {
        try await send("PUT", "/v1/diary/\(date)", body: entry)
    }

    func deleteDiary(date: String) async throws {
        try await sendEmpty("DELETE", "/v1/diary/\(date)")
    }

    /// Everything that changed after `sinceSeq` (entries, triggers, episodes, tombstones included).
    func pullDiary(sinceSeq: Int) async throws -> DiaryPullResponse {
        try await send("GET", "/v1/diary", query: ["since_seq": String(sinceSeq)])
    }

    // MARK: Custom triggers

    func createTrigger(_ request: CreateTriggerRequest) async throws -> TriggerDTO {
        try await send("POST", "/v1/triggers", body: request)
    }

    @discardableResult
    func updateTrigger(id: String, _ request: UpdateTriggerRequest) async throws -> TriggerDTO {
        try await send("PATCH", "/v1/triggers/\(id)", body: request)
    }

    // MARK: Episodes

    @discardableResult
    func putEpisode(id: UUID, _ request: EpisodeRequest) async throws -> EpisodeDTO {
        try await send("PUT", "/v1/episodes/\(id.uuidString.lowercased())", body: request)
    }

    func deleteEpisode(id: String) async throws {
        try await sendEmpty("DELETE", "/v1/episodes/\(id)")
    }

    // MARK: Forecast

    /// Returns the decoded forecast and the raw JSON (cached for offline use).
    func forecast(asOf: String) async throws -> (ForecastDTO, Data) {
        let data = try await raw("GET", "/v1/forecast", query: ["as_of": asOf])
        return (try decode(ForecastDTO.self, from: data), data)
    }

    func forecastHistory(asOf: String, days: Int = 30) async throws -> (ForecastHistoryDTO, Data) {
        let data = try await raw("GET", "/v1/forecast/history", query: ["as_of": asOf, "days": String(days)])
        return (try decode(ForecastHistoryDTO.self, from: data), data)
    }

    // MARK: Weather

    func weatherSuggestion(date: String) async throws -> WeatherSuggestionDTO {
        try await send("GET", "/v1/weather/suggestion", query: ["date": date])
    }

    // MARK: Health

    func health() async throws -> HealthDTO {
        try await send("GET", "/health", authenticated: false)
    }

    // MARK: - Plumbing

    private func send<Response: Decodable>(
        _ method: String,
        _ path: String,
        query: [String: String] = [:],
        authenticated: Bool = true
    ) async throws -> Response {
        let data = try await raw(method, path, query: query, body: nil, authenticated: authenticated)
        return try decode(Response.self, from: data)
    }

    private func send<Body: Encodable, Response: Decodable>(
        _ method: String,
        _ path: String,
        body: Body,
        authenticated: Bool = true
    ) async throws -> Response {
        let data = try await raw(method, path, body: try JSONEncoder().encode(body), authenticated: authenticated)
        return try decode(Response.self, from: data)
    }

    private func sendEmpty(_ method: String, _ path: String) async throws {
        _ = try await raw(method, path)
    }

    private func raw(
        _ method: String,
        _ path: String,
        query: [String: String] = [:],
        body: Data? = nil,
        authenticated: Bool = true
    ) async throws -> Data {
        guard var components = URLComponents(string: session.baseURL) else { throw APIError.invalidURL }
        components.path = components.path.trimmingSuffix("/") + path
        if !query.isEmpty {
            components.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else { throw APIError.invalidURL }

        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if authenticated {
            guard let userID = session.userID else { throw APIError.notSignedIn }
            request.setValue(userID, forHTTPHeaderField: "X-User-Id")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch {
            throw APIError.offline
        }

        guard let http = response as? HTTPURLResponse else { throw APIError.offline }
        guard (200..<300).contains(http.statusCode) else {
            let body = try? JSONDecoder().decode(APIErrorBody.self, from: data)
            throw APIError.server(status: http.statusCode, code: body?.code, message: body?.message)
        }
        return data
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            // Only the type name is reported — never the body.
            throw APIError.decoding(String(describing: T.self))
        }
    }
}

private extension String {
    func trimmingSuffix(_ suffix: String) -> String {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
    }
}
