import Foundation
import Observation

/// Navigation state: which flow is showing and which tab is selected.
/// Data lives in `LocalStore`; this only tracks where the user is.
@MainActor
@Observable
final class AppState {

    enum Route {
        case onboarding, login, registration, verifyEmail, basicInfoSetup, main
    }

    var route: Route = .onboarding
    var selectedTab: Tab = .today

    enum Tab: String, CaseIterable, Identifiable {
        case today = "Today", track = "Track", diary = "Diary"
        case insights = "Insights", profile = "Profile"
        var id: String { rawValue }

        var icon: String {
            switch self {
            case .today: "sun.max"
            case .track: "heart.text.square"
            case .diary: "calendar"
            case .insights: "chart.line.uptrend.xyaxis"
            case .profile: "person.crop.circle"
            }
        }
    }

    /// Set during registration so the follow-up setup steps can reference it.
    var pendingEmail: String = ""
    var pendingName: String = ""

    func showMain() {
        route = .main
        selectedTab = .today
    }

    func showOnboarding() {
        route = .onboarding
        pendingEmail = ""
        pendingName = ""
    }
}
