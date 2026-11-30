import SwiftUI

struct TodayView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: TodayViewModel

    init(viewModel: TodayViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScreenScaffold {
            AppHeader(
                title: "Today",
                subtitle: Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day())
            )
        } content: {
            // Today, tomorrow, the week strip and the metric tiles fit one screen;
            // a long list of marked triggers scrolls.
            VStack(spacing: 12) {
                if let message = viewModel.conflictMessage {
                    ConflictBanner(message: message) { viewModel.dismissConflict() }
                }
                todayCard
                riskCard
                weekRiskCard

                VStack(alignment: .leading, spacing: 10) {
                    Text("Today's Check-in Metrics")
                        .font(.auraSection)
                        .foregroundStyle(Theme.Palette.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if viewModel.todayCheckIn == nil {
                        VStack(spacing: 12) {
                            Text("No check-in logged for today yet.")
                                .font(.auraSubhead)
                                .foregroundStyle(Theme.Palette.inkMuted)
                            SecondaryButton(title: "Start Daily Check-in") {
                                viewModel.startCheckIn()
                            }
                        }
                        .auraCard()
                    } else {
                        HStack(spacing: 8) {
                            ForEach(viewModel.metrics) { metric in
                                MetricTile(
                                    icon: metric.icon,
                                    caption: metric.caption,
                                    value: metric.value,
                                    tint: metric.level.tint,
                                    background: metric.level.background
                                )
                            }
                        }
                        markedTriggers
                    }
                }
            }
            .padding(.top, 4)
        } bottom: {
            VStack(spacing: 12) {
                PrimaryButton(
                    title: viewModel.activeEpisode == nil ? "I'm having a migraine" : "View active episode",
                    icon: "exclamationmark.triangle",
                    fill: Theme.Palette.high
                ) {
                    viewModel.showsMigraineEntry = true
                }
            }
            .padding(.horizontal, Theme.Spacing.screen)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            // Opaque, so scrolled cards never show through the button area.
            .background(
                Theme.Palette.canvas
                    .shadow(color: Theme.Palette.ink.opacity(0.06), radius: 8, y: -4)
            )
        }
        .refreshable { await viewModel.refresh() }
        .task(id: dependencies.store.revision) { viewModel.load() }
        .task { await viewModel.loadTodayForecast() }
        .sheet(isPresented: $viewModel.showsMigraineEntry) {
            MigraineEntryView(viewModel: MigraineEntryViewModel(dependencies: dependencies, episode: viewModel.activeEpisode))
        }
        .sheet(isPresented: $viewModel.showsForecast) {
            WeeklyForecastView(viewModel: WeeklyForecastViewModel(dependencies: dependencies))
        }
    }

    /// Today's outcome next to the forecast that was made for today.
    private var todayCard: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Today")
                    .font(.auraSection)
                    .foregroundStyle(Theme.Palette.ink)
                Text(viewModel.todayOutcome)
                    .font(.auraCaption)
                    .foregroundStyle(viewModel.migraineToday ? Theme.Palette.high : Theme.Palette.inkMuted)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                if viewModel.migraineToday {
                    StatusPill(text: "Migraine logged", tint: .white, background: Theme.Palette.high)
                }
                if let forecast = viewModel.todayForecast {
                    Text("Forecast \(Int((forecast.probability * 100).rounded()))% · \(forecast.band.shortTitle)")
                        .font(.auraFootnoteStrong)
                        .foregroundStyle(forecast.band.textColor)
                } else {
                    Text("No forecast for today")
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkFaint)
                }
            }
        }
        .auraCard(padding: 14)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var markedTriggers: some View {
        let triggers = viewModel.markedTriggers
        VStack(alignment: .leading, spacing: 8) {
            Text(triggers.isEmpty ? "No triggers marked today" : "Triggers marked today")
                .font(.auraCaptionStrong)
                .foregroundStyle(Theme.Palette.inkMuted)
            if !triggers.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(triggers) { trigger in
                        HStack(spacing: 5) {
                            Image(systemName: trigger.icon)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.Palette.brand)
                            Text(trigger.name)
                                .font(.auraFootnoteStrong)
                                .foregroundStyle(Theme.Palette.ink)
                            if trigger.isCustom { CustomTriggerMark() }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Theme.Palette.surface)
                        .clipShape(.capsule)
                        .overlay(Capsule().stroke(Theme.Palette.border, lineWidth: 1))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var riskCard: some View {
        VStack(spacing: 12) {
            if let forecast = viewModel.forecast, let tomorrow = viewModel.tomorrow {
                HStack(alignment: .center, spacing: 16) {
                    RiskGauge(score: tomorrow.percent, band: tomorrow.band, size: 96)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tomorrow's Risk")
                            .font(.auraSection)
                            .foregroundStyle(Theme.Palette.ink)
                        Text(viewModel.riskSummary)
                            .font(.auraCaption)
                            .foregroundStyle(Theme.Palette.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // Full width, so the date doesn't wrap onto its own line.
                ForecastStatusBadge(forecast: forecast, isStale: viewModel.isStale)
                ResearchDisclaimer(text: "Research estimate, not medical advice. Not clinically validated.")
            } else {
                Text("Tomorrow's Risk")
                    .font(.auraSection)
                    .foregroundStyle(Theme.Palette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                noForecast
            }
        }
        .auraCard(padding: 16)
    }

    private var noForecast: some View {
        VStack(spacing: 10) {
            if viewModel.isLoading {
                ProgressView()
                Text("Loading your forecast…")
                    .font(.auraSubhead)
                    .foregroundStyle(Theme.Palette.inkMuted)
            } else {
                Text(viewModel.errorMessage ?? "No forecast yet.")
                    .font(.auraSubhead)
                    .foregroundStyle(Theme.Palette.inkMuted)
                    .multilineTextAlignment(.center)
                SecondaryButton(title: "Retry", icon: "arrow.clockwise") {
                    Task { await viewModel.refresh() }
                }
            }
        }
        // Same height while loading and after, so the cards below don't jump.
        .frame(maxWidth: .infinity, minHeight: 120)
    }

    /// The next 7 days in the Diary week-strip style; tapping opens the weekly forecast.
    private var weekRiskCard: some View {
        Button {
            viewModel.showsForecast = true
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("This Week's Risk")
                        .font(.auraSection)
                        .foregroundStyle(Theme.Palette.ink)
                    Spacer()
                    if let peak = viewModel.forecast?.peak {
                        Text("Peak \(viewModel.weekday(peak.date, style: .abbreviated)) · \(peak.percent)%")
                            .font(.auraFootnoteStrong)
                            .foregroundStyle(peak.band.textColor)
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.Palette.inkFaint)
                }

                HStack(spacing: 6) {
                    if let days = viewModel.forecast?.days, !days.isEmpty {
                        ForEach(days) { day in
                            weekDay(day)
                        }
                    } else {
                        ForEach(0..<7, id: \.self) { _ in
                            weekDayPlaceholder
                        }
                    }
                }
            }
            .auraCard(padding: 16)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.forecast == nil)
        .accessibilityLabel("This week's risk. Opens the weekly forecast.")
    }

    private func weekDay(_ day: ForecastDTO.Day) -> some View {
        VStack(spacing: 5) {
            Text(viewModel.weekday(day.date, style: .narrow))
                .font(.auraFootnote)
                .foregroundStyle(Theme.Palette.inkFaint)
            Text(viewModel.dayNumber(day.date))
                .font(.auraCaptionStrong)
                .foregroundStyle(day.band == .low ? Theme.Palette.ink : .white)
                .frame(width: 32, height: 32)
                .background(day.band == .low ? day.band.softColor : day.band.fillColor)
                .clipShape(.circle)
                .overlay(
                    Circle().stroke(
                        day.id == viewModel.forecast?.peak?.id ? Theme.Palette.ink.opacity(0.5) : .clear,
                        lineWidth: 1.5
                    )
                )
            Text("\(day.percent)%")
                .font(.auraFootnoteStrong)
                .foregroundStyle(day.band.textColor)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(LocalDay.shortLabel(for: day.date)): \(day.percent) percent, \(day.band.title)")
    }

    private var weekDayPlaceholder: some View {
        VStack(spacing: 5) {
            Text(" ").font(.auraFootnote)
            Circle()
                .fill(Theme.Palette.canvas)
                .frame(width: 32, height: 32)
            Text("—")
                .font(.auraFootnoteStrong)
                .foregroundStyle(Theme.Palette.inkFaint)
        }
        .frame(maxWidth: .infinity)
    }
}
