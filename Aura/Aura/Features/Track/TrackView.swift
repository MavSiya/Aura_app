import SwiftUI

/// Daily check-in form. Each of the 18 model triggers is answered exactly
/// once here (see `TrackViewModel.Section`), plus the user's own triggers.
struct TrackView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: TrackViewModel

    init(viewModel: TrackViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScreenScaffold {
            AppHeader(title: "Daily Check-in", subtitle: viewModel.subtitle) {
                if viewModel.isSheet {
                    Button("Close") { dismiss() }
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.brand)
                }
            }
        } content: {
            VStack(spacing: 20) {
                if let message = viewModel.conflictMessage {
                    ConflictBanner(message: message) { viewModel.dismissConflict() }
                }
                migraineCard
                sleepCard
                stressCard
                foodCard
                medicationCard
                bodyCard
                environmentCard
                lifestyleCard
                customTriggersCard
            }
            .padding(.top, 4)
        } bottom: {
            VStack(spacing: 8) {
                if viewModel.didSave {
                    Text("Check-in saved")
                        .font(.auraFootnoteStrong)
                        .foregroundStyle(Theme.Palette.low)
                } else if viewModel.unknownCount > 0 {
                    Button {
                        viewModel.markRestAsNo()
                    } label: {
                        Text("Mark rest as No (\(viewModel.unknownCount) not answered)")
                            .font(.auraFootnoteStrong)
                            .foregroundStyle(Theme.Palette.brand)
                    }
                    .buttonStyle(.plain)
                }
                PrimaryButton(title: "Save Daily Check-in", icon: "checkmark") {
                    viewModel.save()
                }
            }
            .padding(.horizontal, Theme.Spacing.screen)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(
                Theme.Palette.canvas
                    .shadow(color: Theme.Palette.ink.opacity(0.06), radius: 8, y: -4)
            )
        }
        .sheet(isPresented: $viewModel.showsAddTrigger) {
            AddTriggerView(viewModel: AddTriggerViewModel(dependencies: dependencies))
        }
        .sheet(isPresented: $viewModel.showsEpisodeForm, onDismiss: { viewModel.refreshLists() }) {
            MigraineEntryView(viewModel: MigraineEntryViewModel(
                dependencies: dependencies,
                episode: viewModel.episodeForDay,
                startDate: viewModel.episodeStartDate
            ))
        }
        .task { viewModel.load() }
        .task(id: dependencies.store.revision) { viewModel.refreshLists() }
        .task(id: viewModel.conflictID) { viewModel.reloadAfterConflict() }
        .task { await viewModel.loadWeatherSuggestion() }
        .onChange(of: viewModel.shouldDismiss) { _, done in
            if done { dismiss() }
        }
    }

    // MARK: Building blocks

    private func chips(_ triggers: [StandardTrigger]) -> some View {
        FlowLayout(spacing: 8) {
            ForEach(triggers) { trigger in
                TriStateChip(
                    title: trigger.label,
                    value: viewModel.value(for: trigger),
                    isDerived: viewModel.isDerived(trigger)
                ) {
                    viewModel.cycle(trigger)
                }
            }
        }
    }

    /// The user's own triggers of one category, shown in that category's card.
    @ViewBuilder
    private func customChips(_ category: TriggerCategory) -> some View {
        let triggers = viewModel.customTriggers(in: category)
        if !triggers.isEmpty {
            FlowLayout(spacing: 8) {
                ForEach(triggers) { trigger in
                    TriStateChip(
                        title: trigger.name,
                        value: viewModel.value(forCustom: trigger.triggerID),
                        isCustom: true
                    ) {
                        viewModel.cycleCustom(trigger.triggerID)
                    }
                }
            }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.auraCaptionStrong)
            .foregroundStyle(Theme.Palette.inkMuted)
    }

    // MARK: Cards

    private var migraineCard: some View {
        SectionCard(title: viewModel.isToday ? "Migraine Today" : "Migraine That Day") {
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $viewModel.migraineSwitch) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(viewModel.isToday ? "Migraine today" : "Migraine that day")
                            .font(.auraSubheadStrong)
                            .foregroundStyle(Theme.Palette.ink)
                        Text(viewModel.hasEpisodeToday
                             ? "An episode is logged for this day."
                             : "Turn on to log the episode. Saving with it off records no migraine.")
                            .font(.auraFootnote)
                            .foregroundStyle(viewModel.hasEpisodeToday ? Theme.Palette.high : Theme.Palette.inkFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(Theme.Palette.high)

                Button {
                    viewModel.showsEpisodeForm = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: viewModel.hasEpisodeToday ? "square.and.pencil" : "plus")
                            .font(.system(size: 12, weight: .bold))
                        Text(viewModel.hasEpisodeToday ? "Edit migraine details" : "Add migraine details")
                            .font(.auraCaptionStrong)
                    }
                    .foregroundStyle(Theme.Palette.brand)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
        .confirmationDialog(
            "Remove the logged episode?",
            isPresented: $viewModel.confirmsEpisodeRemoval,
            titleVisibility: .visible
        ) {
            Button("Remove Episode", role: .destructive) { viewModel.removeEpisode() }
        } message: {
            Text("This deletes the whole episode, including every day it covers.")
        }
    }

    /// Cheese and chocolate are asked separately; the model gets "either".
    private var foodItemChips: some View {
        FlowLayout(spacing: 8) {
            ForEach(FoodItem.allCases) { item in
                TriStateChip(title: item.label, value: viewModel.value(forFood: item)) {
                    viewModel.cycleFood(item)
                }
            }
        }
    }

    private var sleepCard: some View {
        SectionCard(title: "Sleep") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Sleep duration")
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.ink)
                    Spacer()
                    if let hours = viewModel.sleepHours {
                        Text(String(format: "%.1f hours", hours))
                            .font(.auraCaptionStrong)
                            .foregroundStyle(Theme.Palette.brand)
                        Button {
                            viewModel.sleepHours = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Theme.Palette.inkFaint)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear sleep")
                    } else {
                        Button("Not logged — tap to add") { viewModel.sleepHours = 7.5 }
                            .font(.auraCaptionStrong)
                            .foregroundStyle(Theme.Palette.brand)
                            .buttonStyle(.plain)
                    }
                }
                if viewModel.sleepHours != nil {
                    Slider(
                        value: Binding(
                            get: { viewModel.sleepHours ?? 7.5 },
                            set: { viewModel.sleepHours = $0 }
                        ),
                        in: 0...12,
                        step: 0.5
                    )
                    .tint(Theme.Palette.brand)
                }
                InputHint(text: "Counts as poor sleep below 6 h, oversleeping above 9 h.")
                InputHint(text: viewModel.numericCaption(for: .sleepHours), icon: "person.crop.circle.badge.checkmark")
                chips(TrackViewModel.Section.sleep.chipTriggers)
            }
        }
    }

    private var stressCard: some View {
        SectionCard(title: "Stress & Mood") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(StressLevel.allCases) { level in
                        let isSelected = level == viewModel.stress
                        Button {
                            viewModel.selectStress(level)
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: level.symbol)
                                    .font(.system(size: 22, weight: .semibold))
                                    .frame(height: 28)
                                    .foregroundStyle(isSelected ? Theme.Palette.brand : Theme.Palette.inkFaint)
                                Text(level.label)
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(isSelected ? Theme.Palette.brand : Theme.Palette.inkFaint)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(isSelected ? Theme.Palette.brandSoft : Theme.Palette.canvas)
                            .clipShape(.rect(cornerRadius: Theme.Radius.chip))
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.Radius.chip)
                                    .stroke(isSelected ? Theme.Palette.brand : .clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                InputHint(text: "Counts as stress at Tense or above.")
                InputHint(text: viewModel.numericCaption(for: .stressLevel), icon: "person.crop.circle.badge.checkmark")
                chips(TrackViewModel.Section.stressAndMood.chipTriggers)
            }
        }
    }

    private var foodCard: some View {
        SectionCard(title: "Food & Drink") {
            VStack(alignment: .leading, spacing: 14) {
                OptionalCounterRow(title: "Water", unit: "cup", value: $viewModel.waterCups)
                InputHint(text: "Below 4 cups counts as dehydration (one of your personal triggers).")
                Divider().overlay(Theme.Palette.border)
                OptionalCounterRow(title: "Caffeine", unit: "cup", value: $viewModel.caffeineCups)
                InputHint(text: "Counts as caffeine above 2 cups.")
                foodItemChips
                chips(TrackViewModel.Section.foodAndDrink.chipTriggers)
                customChips(.food)
            }
        }
    }

    private var medicationCard: some View {
        SectionCard(title: "Medication Intake") {
            VStack(spacing: 12) {
                Toggle(isOn: $viewModel.tookPreventative) {
                    Text("Took preventative meds?")
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.ink)
                }
                .tint(Theme.Palette.brand)

                if viewModel.tookPreventative {
                    VStack(spacing: 8) {
                        ForEach($viewModel.medications) { $medication in
                            medicationRow($medication)
                        }
                        Button {
                            viewModel.addMedication()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "plus")
                                    .font(.system(size: 12, weight: .bold))
                                Text("Add Medication")
                                    .font(.auraCaptionStrong)
                            }
                            .foregroundStyle(Theme.Palette.brand)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func medicationRow(_ medication: Binding<TrackViewModel.MedicationDraft>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "pills")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.Palette.brand)
                .frame(width: 32, height: 32)
                .background(Theme.Palette.brandSoft)
                .clipShape(.rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                TextField("Medication name", text: medication.name)
                    .font(.auraCaptionStrong)
                    .foregroundStyle(Theme.Palette.ink)
                TextField("Dosage, e.g. 80mg", text: medication.dosage)
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkFaint)
            }
            Spacer()
            Button {
                viewModel.removeMedication(medication.wrappedValue.id)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.Palette.inkFaint)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove medication")
        }
        .padding(10)
        .background(Theme.Palette.canvas)
        .clipShape(.rect(cornerRadius: Theme.Radius.chip))
    }

    private var bodyCard: some View {
        SectionCard(title: "Body", subtitle: "Tap a chip to answer Yes or No") {
            VStack(alignment: .leading, spacing: 14) {
                caption("Activity level")
                HStack(spacing: 8) {
                    ForEach(ActivityLevel.allCases) { level in
                        let isSelected = viewModel.activity == level
                        Button {
                            viewModel.selectActivity(level)
                        } label: {
                            Text(level.rawValue)
                                .font(.auraCaptionStrong)
                                .foregroundStyle(isSelected ? .white : Theme.Palette.inkMuted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(isSelected ? Theme.Palette.brand : Theme.Palette.surface)
                                .clipShape(.rect(cornerRadius: Theme.Radius.chip))
                                .overlay(
                                    RoundedRectangle(cornerRadius: Theme.Radius.chip)
                                        .stroke(isSelected ? .clear : Theme.Palette.border, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                InputHint(text: "Intense counts as exercise; None or Light as no exercise.")

                if viewModel.asksCyclePhase {
                    caption("Cycle phase")
                    FlowLayout(spacing: 8) {
                        ForEach(CyclePhase.allCases) { phase in
                            SelectableChip(title: phase.rawValue, isSelected: viewModel.cyclePhase == phase) {
                                viewModel.selectCyclePhase(phase)
                            }
                        }
                    }
                    InputHint(text: "Menstruation, ovulation or PMS counts as a hormonal change. Tap again to clear.")
                }

                chips(TrackViewModel.Section.body.chipTriggers)
                customChips(.hormonal)
            }
        }
    }

    private var environmentCard: some View {
        SectionCard(title: "Environment") {
            VStack(alignment: .leading, spacing: 14) {
                WeatherCard(viewModel: viewModel)
                chips(TrackViewModel.Section.environment.chipTriggers)
                customChips(.environment)
            }
        }
    }

    private var lifestyleCard: some View {
        SectionCard(title: "Lifestyle") {
            VStack(alignment: .leading, spacing: 14) {
                chips(TrackViewModel.Section.lifestyle.chipTriggers)
                customChips(.lifestyle)
            }
        }
    }

    private var customTriggersCard: some View {
        SectionCard(title: "Your Triggers", subtitle: "Custom triggers appear in the card of their category") {
            VStack(alignment: .leading, spacing: 14) {
                customChips(.other)

                Button {
                    viewModel.showsAddTrigger = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                        Text("Add Custom Trigger")
                            .font(.auraCaptionStrong)
                    }
                    .foregroundStyle(Theme.Palette.brand)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Weather suggestion with OK / Edit, or a manual Yes/No when there is none.
private struct WeatherCard: View {
    let viewModel: TrackViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let answer = viewModel.weatherAnswer, !viewModel.isEditingWeather {
                answered(answer)
            } else if case let .suggestion(suggestion) = viewModel.weather, !viewModel.isEditingWeather {
                suggested(suggestion)
            } else if case .loading = viewModel.weather {
                row(icon: "cloud.sun", text: "Checking today's weather…") { ProgressView().controlSize(.small) }
            } else {
                manual
            }
        }
        .padding(10)
        .background(Theme.Palette.moderateSoft)
        .clipShape(.rect(cornerRadius: Theme.Radius.chip))
    }

    private func row<Accessory: View>(icon: String, text: String, @ViewBuilder accessory: () -> Accessory) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.Palette.moderate)
            Text(text)
                .font(.auraCaption)
                .foregroundStyle(Theme.Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            accessory()
        }
    }

    private func answered(_ changed: Bool) -> some View {
        let source: String = switch viewModel.weatherSource {
        case .autoConfirmed?: "Auto-detected, confirmed"
        case .autoEdited?: "Edited"
        default: "Your answer"
        }
        return VStack(alignment: .leading, spacing: 4) {
            row(icon: changed ? "cloud.bolt" : "sun.max", text: "Weather change: \(changed ? "Yes" : "No")") {
                Button("Change") { viewModel.isEditingWeather = true }
                    .font(.auraCaptionStrong)
                    .foregroundStyle(Theme.Palette.brand)
                    .buttonStyle(.plain)
            }
            Text([source, viewModel.weatherSummary].compactMap { $0 }.joined(separator: " · "))
                .font(.auraFootnote)
                .foregroundStyle(Theme.Palette.inkFaint)
                .lineLimit(2)
                .padding(.leading, 22)
        }
    }

    private func suggested(_ suggestion: WeatherSuggestionDTO) -> some View {
        let changed = suggestion.suggested == 1
        return VStack(alignment: .leading, spacing: 10) {
            row(
                icon: changed ? "cloud.bolt" : "sun.max",
                text: changed ? "Weather changed today — Auto" : "Weather stable today — Auto"
            ) { EmptyView() }
            if let evidence = WeatherService.evidenceText(suggestion.evidence) {
                Text(evidence)
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkFaint)
            }
            HStack(spacing: 8) {
                SelectableChip(title: "OK", isSelected: true) { viewModel.confirmWeatherSuggestion() }
                SelectableChip(title: "Edit", isSelected: false) { viewModel.isEditingWeather = true }
            }
        }
    }

    private var manual: some View {
        VStack(alignment: .leading, spacing: 10) {
            row(icon: "cloud.sun", text: "Did the weather change noticeably today?") { EmptyView() }
            HStack(spacing: 8) {
                SelectableChip(title: "Yes", isSelected: viewModel.weatherAnswer == true) { viewModel.answerWeather(true) }
                SelectableChip(title: "No", isSelected: viewModel.weatherAnswer == false) { viewModel.answerWeather(false) }
                if viewModel.weatherAnswer != nil {
                    SelectableChip(title: "Not sure", isSelected: false) { viewModel.clearWeatherAnswer() }
                }
            }
        }
    }
}
