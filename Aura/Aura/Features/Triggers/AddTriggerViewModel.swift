import Foundation
import Observation

/// Form for a personal trigger. The model learns its weight per user
/// once there is enough data (it starts in "learning" on the server).
@MainActor
@Observable
final class AddTriggerViewModel {
    var name = ""
    var category: TriggerCategory = .environment
    var iconName = "sun.max"
    var notes = ""
    var showsInQuickTriggers = true
    /// Set after saving; presents the confirmation screen.
    var savedTrigger: CustomTrigger?

    /// Icon palette from the design's `icon-row`.
    let icons = [
        "sun.max", "star", "cloud.bolt", "drop", "moon",
        "flame", "leaf", "snowflake", "wind", "thermometer.medium",
        "fork.knife", "cup.and.saucer", "wineglass", "carrot", "takeoutbag.and.cup.and.straw",
        "pills", "bandage", "heart", "lungs", "eye",
        "figure.run", "bed.double", "briefcase", "car", "airplane",
        "desktopcomputer", "iphone", "speaker.wave.3", "lightbulb", "nose"
    ]

    @ObservationIgnored private let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canSave: Bool { !trimmedName.isEmpty }

    func save() {
        guard canSave else { return }
        let trigger = CustomTrigger(
            triggerID: CustomTrigger.makeID(from: trimmedName),
            name: trimmedName,
            category: category,
            iconName: iconName,
            notes: notes,
            showsInQuickTriggers: showsInQuickTriggers
        )
        dependencies.store.context.insert(trigger)
        dependencies.store.save()
        dependencies.sync.requestSync()
        savedTrigger = trigger
    }

    func reset() {
        name = ""
        category = .environment
        iconName = "sun.max"
        notes = ""
        showsInQuickTriggers = true
        savedTrigger = nil
    }
}
