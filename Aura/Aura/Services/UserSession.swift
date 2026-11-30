import Foundation
import Observation
import Security

/// Who is signed in and which server to talk to.
///
/// Auth is mocked: the server hands out a user UUID on sign-up and the app
/// keeps it in the Keychain. Every request sends it as `X-User-Id`.
@MainActor
@Observable
final class UserSession {
    /// The pre-seeded demo user on the backend ("Maya Lin").
    static let demoUserID = "00000000-0000-4000-8000-000000000001"
    static let defaultBaseURL = "http://localhost:8000"

    private(set) var userID: String?

    /// Server address, editable in Account Settings (simulator: localhost, device: LAN IP).
    var baseURL: String {
        didSet { UserDefaults.standard.set(baseURL, forKey: Keys.baseURL) }
    }

    var isSignedIn: Bool { userID != nil }
    var isDemo: Bool { userID == Self.demoUserID }

    private enum Keys {
        static let baseURL = "api_base_url"
        static let keychainAccount = "user_id"
        static let mockAccounts = "mock_accounts"
        static let simulatorUserID = "simulator_user_id"
    }

    init() {
        baseURL = UserDefaults.standard.string(forKey: Keys.baseURL) ?? Self.defaultBaseURL
        userID = Keychain.read(account: Keys.keychainAccount) ?? Self.simulatorFallback
    }

    func signIn(userID: String) {
        self.userID = userID
        Keychain.write(userID, account: Keys.keychainAccount)
        Self.simulatorFallback = userID
    }

    /// Unsigned simulator builds (CODE_SIGNING_ALLOWED = NO) have no Keychain
    /// access, so the session would be lost on every relaunch. Only there, the
    /// mock user ID is mirrored to UserDefaults. Device builds use the Keychain only.
    private static var simulatorFallback: String? {
        get {
            #if targetEnvironment(simulator)
            UserDefaults.standard.string(forKey: Keys.simulatorUserID)
            #else
            nil
            #endif
        }
        set {
            #if targetEnvironment(simulator)
            UserDefaults.standard.set(newValue, forKey: Keys.simulatorUserID)
            #endif
        }
    }

    // MARK: Mock accounts
    //
    // There are no passwords yet. To make "Log In" feel real, the app
    // remembers which user ID belongs to which email *on this device*.

    func rememberedUserID(forEmail email: String) -> String? {
        mockAccounts[email.lowercased()]
    }

    func remember(userID: String, forEmail email: String) {
        guard !email.isEmpty else { return }
        var accounts = mockAccounts
        accounts[email.lowercased()] = userID
        UserDefaults.standard.set(accounts, forKey: Keys.mockAccounts)
    }

    private var mockAccounts: [String: String] {
        UserDefaults.standard.dictionary(forKey: Keys.mockAccounts) as? [String: String] ?? [:]
    }

    func signOut() {
        if let userID { SyncCursor.reset(for: userID) }
        userID = nil
        Keychain.delete(account: Keys.keychainAccount)
        Self.simulatorFallback = nil
    }
}

/// The `latest_seq` returned by the last diary pull, stored per user.
enum SyncCursor {
    static func latestSeq(for userID: String) -> Int {
        UserDefaults.standard.integer(forKey: key(userID))
    }

    static func set(_ seq: Int, for userID: String) {
        UserDefaults.standard.set(seq, forKey: key(userID))
    }

    static func reset(for userID: String) {
        UserDefaults.standard.removeObject(forKey: key(userID))
    }

    private static func key(_ userID: String) -> String { "latest_seq.\(userID)" }
}

/// Minimal Keychain wrapper for one string per account.
enum Keychain {
    private static let service = "com.diploma.aura"

    static func read(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func write(_ value: String, account: String) {
        delete(account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
