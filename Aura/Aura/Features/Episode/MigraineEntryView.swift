import SwiftUI

/// Acute episode logger. Creates a new episode or edits an existing one.
struct MigraineEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: MigraineEntryViewModel

    init(viewModel: MigraineEntryViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScreenScaffold {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(viewModel.title)
                                .font(.auraTitle)
                                .foregroundStyle(Theme.Palette.ink)
                            Text("Started at \(viewModel.startedAt.formatted(date: .omitted, time: .shortened))")
                                .font(.auraSubhead)
                                .foregroundStyle(Theme.Palette.inkMuted)
                        }
                        Spacer()
                        StatusPill(
                            text: viewModel.isActive ? "Ongoing" : (viewModel.episode == nil ? "New" : "Ended"),
                            tint: Theme.Palette.high,
                            background: Theme.Palette.highSoft
                        )
                    }
                }
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.vertical, 16)
            } content: {
                VStack(spacing: 20) {
                    timeCard
                    painCard
                    symptomsCard
                    locationCard
                    medicationCard
                    reliefCard
                }
                .padding(.top, 4)
            } bottom: {
                VStack(spacing: 10) {
                    PrimaryButton(title: "Save Log", icon: "checkmark") {
                        viewModel.save(endEpisode: false)
                        dismiss()
                    }
                    if viewModel.isActive {
                        SecondaryButton(title: "End Episode", tint: Theme.Palette.high, background: Theme.Palette.highSoft) {
                            viewModel.save(endEpisode: true)
                            dismiss()
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.vertical, 12)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.inkMuted)
                }
            }
        }
    }

    // MARK: Cards

    private var timeCard: some View {
        SectionCard(title: "Onset Time") {
            DatePicker("Started at", selection: $viewModel.startedAt, in: ...Date.now)
                .font(.auraSubheadStrong)
                .tint(Theme.Palette.brand)
        }
    }

    private var painCard: some View {
        SectionCard(title: "Pain Intensity Level") {
            VStack(spacing: 12) {
                HStack {
                    Text("Mild")
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkFaint)
                    Spacer()
                    Text("\(viewModel.painLevel) — \(viewModel.painDescriptor)")
                        .font(.auraCaptionStrong)
                        .foregroundStyle(viewModel.painTint)
                    Spacer()
                    Text("Unbearable")
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkFaint)
                }

                Slider(
                    value: Binding(
                        get: { Double(viewModel.painLevel) },
                        set: { viewModel.painLevel = Int($0.rounded()) }
                    ),
                    in: 1...10,
                    step: 1
                )
                .tint(viewModel.painTint)
            }
        }
    }

    private var symptomsCard: some View {
        SectionCard(title: "Active Symptoms") {
            FlowLayout(spacing: 8) {
                ForEach(MigraineEntryViewModel.symptomOptions, id: \.self) { symptom in
                    SelectableChip(title: symptom, isSelected: viewModel.symptoms.contains(symptom)) {
                        viewModel.toggleSymptom(symptom)
                    }
                }
            }
        }
    }

    private var locationCard: some View {
        SectionCard(title: "Pain Location") {
            FlowLayout(spacing: 8) {
                ForEach(MigraineEntryViewModel.locationOptions, id: \.self) { option in
                    SelectableChip(title: option, isSelected: viewModel.location == option) {
                        viewModel.selectLocation(option)
                    }
                }
            }
        }
    }

    private var medicationCard: some View {
        SectionCard(title: "Acute Medication Taken") {
            VStack(spacing: 12) {
                ForEach($viewModel.doses) { $dose in
                    VStack(spacing: 8) {
                        HStack(spacing: 10) {
                            TextField("Medication", text: $dose.name)
                                .font(.auraCaptionStrong)
                                .textFieldStyle(.plain)
                            TextField("Dose", text: $dose.dosage)
                                .font(.auraFootnote)
                                .frame(width: 70)
                            Button {
                                viewModel.removeDose(dose.id)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(Theme.Palette.inkFaint)
                            }
                            .buttonStyle(.plain)
                        }
                        DatePicker("Dosage time", selection: $dose.takenAt, displayedComponents: .hourAndMinute)
                            .font(.auraFootnote)
                            .tint(Theme.Palette.brand)
                    }
                    .padding(12)
                    .background(Theme.Palette.canvas)
                    .clipShape(.rect(cornerRadius: Theme.Radius.chip))
                }

                Button {
                    viewModel.addDose()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                        Text("Add Another Medication")
                            .font(.auraCaptionStrong)
                    }
                    .foregroundStyle(Theme.Palette.brand)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var reliefCard: some View {
        SectionCard(
            title: "Pain Relief Status",
            subtitle: "Track when your pain changes to see which treatments work best"
        ) {
            VStack(spacing: 10) {
                reliefOption(.improved, title: "Pain Improved", detail: "Pain is decreasing but still present")
                reliefOption(.resolved, title: "Pain Resolved", detail: "Pain has completely gone away")

                if viewModel.relief != .ongoing {
                    DatePicker("Time of improvement", selection: $viewModel.reliefAt, displayedComponents: .hourAndMinute)
                        .font(.auraCaptionStrong)
                        .tint(Theme.Palette.brand)
                }
            }
        }
    }

    private func reliefOption(_ option: PainRelief, title: String, detail: String) -> some View {
        let isSelected = viewModel.relief == option
        return Button {
            viewModel.toggleRelief(option)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(isSelected ? Theme.Palette.low : Theme.Palette.inkFaint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.auraCaptionStrong)
                        .foregroundStyle(Theme.Palette.ink)
                    Text(detail)
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkFaint)
                }
                Spacer()
            }
            .padding(12)
            .background(isSelected ? Theme.Palette.lowSoft : Theme.Palette.canvas)
            .clipShape(.rect(cornerRadius: Theme.Radius.chip))
        }
        .buttonStyle(.plain)
    }
}
