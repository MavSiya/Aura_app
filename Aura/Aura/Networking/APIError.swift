import Foundation

/// Everything that can go wrong talking to the Aura server.
enum APIError: LocalizedError, Equatable {
    /// No connection, timeout, server not running.
    case offline
    /// No user ID yet (not signed in).
    case notSignedIn
    /// The server answered with an error `{code, message}`.
    case server(status: Int, code: String?, message: String?)
    /// The response didn't match the expected JSON.
    case decoding(String)
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .offline:
            "Can't reach the Aura server. Check your connection or the server address in Settings."
        case .notSignedIn:
            "You're not signed in."
        case let .server(status, code, message):
            message ?? code ?? "Server error (\(status))."
        case .decoding:
            "The server sent an unexpected response."
        case .invalidURL:
            "The server address in Settings is not a valid URL."
        }
    }

    /// Client errors (4xx) mean the request itself was rejected — retrying
    /// the same request won't help.
    var isClientError: Bool {
        if case let .server(status, _, _) = self { return (400..<500).contains(status) }
        return false
    }

    var status: Int? {
        if case let .server(status, _, _) = self { return status }
        return nil
    }
}
