import SwiftUI

/// Risk trend with logged outcomes, trigger associations and a personal finding.
struct InsightsView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: InsightsViewModel

    init(viewModel: InsightsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScreenScaffold {
            AppHeader(title: "Aura Insights", subtitle: "Predictive pattern analysis")
        } content: {
            VStack(spacing: 20) {
                trendCard
                if !viewModel.personalization.isEmpty { personalizationCard }
                associationsCard
                findingCard
                ResearchDisclaimer(text: "Risk values are research estimates, not medical advice — the PAMP-7 model has not been clinically validated. Trigger figures are associations in your diary, not causes.")
            }
            .padding(.top, 4)
        } bottom: {
            EmptyView()
        }
        .task(id: viewModel.period) { await viewModel.loadHistory() }
        .task(id: dependencies.store.revision) { viewModel.loadAssociations() }
        .refreshable { await viewModel.loadHistory() }
    }

    private var trendCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Estimated Risk")
                    .font(.auraSection)
                    .foregroundStyle(Theme.Palette.ink)
                Spacer()
                if let band = viewModel.currentBand {
                    StatusPill(text: band.shortTitle, tint: band.textColor, background: band.softColor)
                }
            }

            SegmentedSelector(
                items: InsightsViewModel.Period.allCases,
                title: \.title,
                selection: $viewModel.period
            )

            if viewModel.historyIsStale {
                StatusPill(
                    text: "Saved copy · offline",
                    tint: Theme.Palette.moderate,
                    background: Theme.Palette.moderateSoft
                )
            }

            if let message = viewModel.historyMessage {
                Text(message)
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkFaint)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                RiskHistoryChart(points: viewModel.chartPoints, isPersonal: viewModel.bands.isPersonal)
                    .frame(height: 170)
                RiskHistoryLegend()
                Label(viewModel.bands.summary, systemImage: viewModel.bands.isPersonal ? "person.crop.circle.badge.checkmark" : "slider.horizontal.below.rectangle")
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                if let summary = viewModel.outcomeSummary {
                    Text(summary)
                        .font(.auraFootnoteStrong)
                        .foregroundStyle(Theme.Palette.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack {
                Text(viewModel.firstLabel)
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkFaint)
                Spacer()
                Text(viewModel.currentLabel)
                    .font(.auraFootnoteStrong)
                    .foregroundStyle(viewModel.currentBand?.textColor ?? Theme.Palette.inkMuted)
            }
        }
        .auraCard()
    }

    private var personalizationCard: some View {
        SectionCard(
            title: "Personal Sleep & Stress Model",
            subtitle: "Uses your exact hours and stress level once there is enough of your own data"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(viewModel.personalization) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Image(systemName: NumericInput(rawValue: item.id)?.icon ?? "slider.horizontal.3")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.Palette.brand)
                            Text(item.displayName)
                                .font(.auraSubheadBold)
                                .foregroundStyle(Theme.Palette.ink)
                            Spacer()
                            Image(systemName: item.status == .active ? "checkmark.seal.fill" : item.status == .inactive ? "minus.circle" : "hourglass")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(item.status == .active ? Theme.Palette.low : Theme.Palette.inkFaint)
                        }
                        Text(InsightsViewModel.personalizationDetail(item))
                            .font(.auraCaption)
                            .foregroundStyle(Theme.Palette.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        if item.status == .learning {
                            ProgressView(value: InsightsViewModel.personalizationProgress(item))
                                .tint(Theme.Palette.brand)
                        }
                    }
                }
            }
        }
    }

    private var associationsCard: some View {
        SectionCard(title: "Trigger Associations") {
            VStack(alignment: .leading, spacing: 16) {
                if viewModel.associations.isEmpty {
                    Text("Not enough data yet. A trigger appears here after it has been marked on at least three days.")
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(viewModel.associations) { item in
                        CorrelationBar(
                            title: "\(item.name) · \(item.detail)",
                            percent: item.percent,
                            tint: item.percent >= 70
                                ? Theme.Palette.high
                                : (item.percent >= 50 ? Theme.Palette.moderate : Theme.Palette.brand),
                            caption: "% had a migraine",
                            isCustom: item.isCustom
                        )
                    }
                }
            }
        }
    }

    private var findingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "lightbulb")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.Palette.brand)
                Text("Personal Pattern Finding")
                    .font(.auraSection)
                    .foregroundStyle(Theme.Palette.ink)
            }
            Text("\u{201C}\(viewModel.finding)\u{201D}")
                .font(.auraSubhead)
                .foregroundStyle(Theme.Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.cardPadding)
        .background(Theme.Palette.brandSoft)
        .clipShape(.rect(cornerRadius: Theme.Radius.card))
    }
}
