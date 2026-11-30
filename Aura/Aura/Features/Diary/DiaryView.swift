import SwiftUI

/// Episode history: a week strip for any past week, and the log list with its severity filter.
struct DiaryView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: DiaryViewModel

    init(viewModel: DiaryViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScreenScaffold {
            AppHeader(title: "Migraine Diary", subtitle: "Episodes and daily check-ins") {
                Button {
                    viewModel.showsExport = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.Palette.brand)
                        .frame(width: 34, height: 34)
                        .background(Theme.Palette.brandSoft)
                        .clipShape(.circle)
                }
                .buttonStyle(.plain)
            }
        } content: {
            VStack(spacing: 20) {
                calendarStrip

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(viewModel.logsTitle)
                            .font(.auraSection)
                            .foregroundStyle(Theme.Palette.ink)
                        Spacer()
                        if viewModel.canGoForward {
                            Button("Show recent") { viewModel.showCurrentWeek() }
                                .font(.auraFootnoteStrong)
                                .foregroundStyle(Theme.Palette.brand)
                        }
                    }

                    SegmentedSelector(items: viewModel.filters, title: { $0 }, selection: $viewModel.filter)

                    let items = viewModel.logItems
                    if items.isEmpty {
                        Text(viewModel.emptyMessage)
                            .font(.auraSubhead)
                            .foregroundStyle(Theme.Palette.inkMuted)
                            .frame(maxWidth: .infinity)
                            .auraCard()
                    } else {
                        ForEach(items) { item in
                            switch item {
                            case let .episode(episode): episodeRow(episode)
                            case let .checkIn(checkIn): checkInRow(checkIn)
                            }
                        }
                    }
                }
            }
            .padding(.top, 4)
        } bottom: {
            EmptyView()
        }
        .task(id: dependencies.store.revision) { viewModel.load() }
        .sheet(item: $viewModel.editingEpisode) { episode in
            MigraineEntryView(viewModel: MigraineEntryViewModel(dependencies: dependencies, episode: episode))
        }
        .sheet(item: $viewModel.editingDay) { day in
            TrackView(viewModel: TrackViewModel(dependencies: dependencies, dayKey: day.id, isSheet: true))
        }
        .sheet(isPresented: $viewModel.showsDatePicker, onDismiss: { viewModel.openPendingDay() }) {
            datePickerSheet
        }
        .sheet(isPresented: $viewModel.showsExport) {
            PDFExportPreviewView(viewModel: PDFExportPreviewViewModel(dependencies: dependencies))
        }
    }

    private var calendarStrip: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(viewModel.periodLabel)
                    .font(.auraSection)
                    .foregroundStyle(Theme.Palette.ink)
                Spacer()
                stripButton("chevron.left", label: "Previous week") { viewModel.previousWeek() }
                stripButton("chevron.right", label: "Next week") { viewModel.nextWeek() }
                    .disabled(!viewModel.canGoForward)
                    .opacity(viewModel.canGoForward ? 1 : 0.35)
                stripButton("calendar", label: "Pick a date") {
                    viewModel.pickedDate = .now
                    viewModel.showsDatePicker = true
                }
            }

            HStack(spacing: 6) {
                ForEach(viewModel.weekDays, id: \.self) { day in
                    let hasEpisode = viewModel.hasEpisode(on: day)
                    let isToday = Calendar.current.isDateInToday(day)
                    Button {
                        viewModel.openDay(day)
                    } label: {
                        VStack(spacing: 6) {
                            Text(day.formatted(.dateTime.weekday(.narrow)))
                                .font(.auraFootnote)
                                .foregroundStyle(Theme.Palette.inkFaint)
                            Text(day.formatted(.dateTime.day()))
                                .font(.auraCaptionStrong)
                                .foregroundStyle(hasEpisode ? .white : Theme.Palette.ink)
                                .frame(width: 32, height: 32)
                                .background(hasEpisode ? Theme.Palette.high : Theme.Palette.canvas)
                                .clipShape(.circle)
                                .overlay(
                                    Circle().stroke(
                                        isToday ? Theme.Palette.brand : .clear,
                                        lineWidth: 2
                                    )
                                )
                            // A dot marks days with a check-in.
                            Circle()
                                .fill(viewModel.hasCheckIn(on: day) ? Theme.Palette.brand : .clear)
                                .frame(width: 5, height: 5)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open check-in for \(day.formatted(.dateTime.weekday(.wide).day()))")
                }
            }
        }
        .auraCard()
    }

    private func stripButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.Palette.brand)
                .frame(width: 32, height: 32)
                .background(Theme.Palette.brandSoft)
                .clipShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// Any past date (no future ones); opens that day's check-in.
    private var datePickerSheet: some View {
        NavigationStack {
            VStack(spacing: 16) {
                DatePicker("Day", selection: $viewModel.pickedDate, in: ...Date.now, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .tint(Theme.Palette.brand)
                PrimaryButton(title: "Open Check-in", icon: "checklist") {
                    viewModel.openPickedDate()
                }
                Spacer()
            }
            .padding(Theme.Spacing.screen)
            .navigationTitle("Log a Past Day")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { viewModel.showsDatePicker = false }
                }
            }
        }
        .presentationDetents([.large])
    }

    private func episodeRow(_ episode: MigraineEpisode) -> some View {
        Button {
            viewModel.editingEpisode = episode
        } label: {
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 2) {
                    Text("\(episode.painLevel)")
                        .font(Theme.Font.outfit(.extrabold, 20))
                    Text("/10")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(severityTint(episode))
                .frame(width: 52, height: 52)
                .background(severityBackground(episode))
                .clipShape(.rect(cornerRadius: Theme.Radius.control))

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(episode.startedAt.formatted(.dateTime.month(.abbreviated).day().year()))
                            .font(.auraCaptionStrong)
                            .foregroundStyle(Theme.Palette.ink)
                        Spacer()
                        if episode.isActive {
                            StatusPill(
                                text: "Ongoing",
                                tint: Theme.Palette.high,
                                background: Theme.Palette.highSoft
                            )
                        }
                    }

                    Text(viewModel.medicationSummary(episode))
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkMuted)

                    if let symptoms = viewModel.symptomSummary(episode) {
                        Text(symptoms)
                            .font(.auraFootnote)
                            .foregroundStyle(Theme.Palette.inkFaint)
                    }
                }
            }
            .auraCard(padding: 14)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) {
                viewModel.delete(episode)
            }
        }
    }

    private func checkInRow(_ checkIn: DailyCheckIn) -> some View {
        Button {
            viewModel.openCheckIn(checkIn)
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "checklist")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.Palette.brand)
                    .frame(width: 52, height: 52)
                    .background(Theme.Palette.brandSoft)
                    .clipShape(.rect(cornerRadius: Theme.Radius.control))

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(checkIn.date.formatted(.dateTime.month(.abbreviated).day().year()))
                            .font(.auraCaptionStrong)
                            .foregroundStyle(Theme.Palette.ink)
                        Spacer()
                        Text("Check-in")
                            .font(.auraFootnoteStrong)
                            .foregroundStyle(Theme.Palette.inkFaint)
                    }
                    Text(viewModel.checkInSummary(checkIn))
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .auraCard(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private func severityTint(_ episode: MigraineEpisode) -> Color {
        switch episode.severity {
        case "Mild": Theme.Palette.low
        case "Moderate": Theme.Palette.moderate
        default: Theme.Palette.high
        }
    }

    private func severityBackground(_ episode: MigraineEpisode) -> Color {
        switch episode.severity {
        case "Mild": Theme.Palette.lowSoft
        case "Moderate": Theme.Palette.moderateSoft
        default: Theme.Palette.highSoft
        }
    }
}
