import SwiftUI

/// Signed-in shell: a tab-switched content area above the custom tab bar.
struct MainTabView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 0) {
            switch appState.selectedTab {
            case .today: TodayView(viewModel: TodayViewModel(dependencies: dependencies))
            case .track: TrackView(viewModel: TrackViewModel(dependencies: dependencies))
            case .diary: DiaryView(viewModel: DiaryViewModel(dependencies: dependencies))
            case .insights: InsightsView(viewModel: InsightsViewModel(dependencies: dependencies))
            case .profile: ProfileView(viewModel: ProfileViewModel(dependencies: dependencies))
            }
        }
        .background(Theme.Palette.canvas)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AuraTabBar(selection: Binding(
                get: { appState.selectedTab },
                set: { appState.selectedTab = $0 }
            ))
        }
    }
}
