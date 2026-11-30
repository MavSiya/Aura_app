import Observation
import SwiftUI

/// Lets the user point the app at their Aura server and test it with `GET /health`.
@MainActor
@Observable
final class ServerSettingsViewModel {
    var address: String
    private(set) var status: String?
    private(set) var isHealthy: Bool?
    private(set) var isTesting = false

    private let session: UserSession
    private let api: APIClient

    init(session: UserSession, api: APIClient) {
        self.session = session
        self.api = api
        self.address = session.baseURL
    }

    func save() {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        session.baseURL = trimmed.isEmpty ? UserSession.defaultBaseURL : trimmed
        address = session.baseURL
    }

    func resetToDefault() {
        address = UserSession.defaultBaseURL
        save()
    }

    func test() async {
        save()
        isTesting = true
        defer { isTesting = false }
        do {
            let health = try await api.health()
            isHealthy = health.status == "ok"
            let model = health.modelVersion.map { " · model \($0)" } ?? ""
            status = "Server is \(health.status)\(model)"
        } catch {
            isHealthy = false
            status = (error as? APIError)?.errorDescription ?? APIError.offline.errorDescription
        }
    }
}

struct ServerSettingsSheet: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ServerSettingsContent(viewModel: ServerSettingsViewModel(session: dependencies.session, api: dependencies.api)) {
            dismiss()
        }
    }
}

private struct ServerSettingsContent: View {
    @State private var viewModel: ServerSettingsViewModel
    let onDone: () -> Void

    init(viewModel: ServerSettingsViewModel, onDone: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onDone = onDone
    }

    var body: some View {
        ScreenScaffold {
            AppHeader(title: "Server", subtitle: "Where your diary is stored", showsWordmark: false, onBack: {
                viewModel.save()
                onDone()
            })
        } content: {
            ServerSettingsCard(viewModel: viewModel)
        } bottom: {
            EmptyView()
        }
    }
}

/// The server address card — also embedded in Account Settings.
struct ServerSettingsCard: View {
    @Bindable var viewModel: ServerSettingsViewModel

    var body: some View {
        SectionCard(title: "Server Address", subtitle: "Simulator: http://localhost:8000 · Device: your Mac's LAN IP") {
            VStack(alignment: .leading, spacing: 14) {
                InputField(
                    label: "Base URL",
                    placeholder: UserSession.defaultBaseURL,
                    icon: "server.rack",
                    text: $viewModel.address,
                    keyboard: .URL,
                    capitalization: .never
                )
                .onSubmit { viewModel.save() }

                if let status = viewModel.status {
                    HStack(spacing: 6) {
                        Image(systemName: viewModel.isHealthy == true ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        Text(status).font(.auraFootnote)
                    }
                    .foregroundStyle(viewModel.isHealthy == true ? Theme.Palette.low : Theme.Palette.high)
                }

                HStack(spacing: 12) {
                    SecondaryButton(title: viewModel.isTesting ? "Testing…" : "Test Connection", icon: "bolt.horizontal") {
                        Task { await viewModel.test() }
                    }
                    Button("Reset") { viewModel.resetToDefault() }
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.inkMuted)
                        .buttonStyle(.plain)
                }
            }
        }
    }
}
