import Foundation
import Observation

/// Daily check-in form for one day (today by default).
///
/// The form edits a *draft*; nothing is written until Save. On save the
/// draft is copied into the `DailyCheckIn`, `TriggerMapper` turns it into
/// the 0/1/unknown model values, and the day is queued for sync.
///
/// Every field starts as "not logged". Changing a raw input (e.g. sleep
/// hours) clears the chip answers for the triggers it drives, so the chip
/// follows the new input again.
@MainActor
@Observable
final class TrackViewModel {

    /// A preventative medication row being edited.
    struct MedicationDraft: Identifiable, Equatable {
        let id = UUID()
        var name: String
        var dosage: String
    }

    /// The weather card (PLAN.md §3.4): a server suggestion the user confirms.
    enum WeatherState {
        case idle
        case loading
        case suggestion(WeatherSuggestionDTO)
        case unavailable
    }

    /// Where each of the 18 model triggers is answered on the form. Every
    /// trigger appears exactly once (checked by a unit test).
    enum Section: CaseIterable {
        case sleep, stressAndMood, foodAndDrink, body, environment, lifestyle

        var triggers: [StandardTrigger] {
            switch self {
            case .sleep: [.sleepDeprivation, .oversleep]
            case .stressAndMood: [.stress, .emotionalChange]
            case .foodAndDrink: [.caffeine, .cheeseChocolate, .alcohol, .fasting, .overeating]
            case .body: [.fatigue, .exercise, .hormonalChange]
            // Weather change is answered on the weather card, not a chip.
            case .environment: [.weatherChange, .sunlight, .noise, .odor]
            case .lifestyle: [.smoking, .traveling]
            }
        }

        /// The chips shown in this section. Weather change has its own card;
        /// cheese / chocolate is asked as two `FoodItem` chips.
        var chipTriggers: [StandardTrigger] {
            triggers.filter { $0 != .weatherChange && $0 != FoodItem.modelTrigger }
        }
    }

    let dayKey: String
    /// Opened from the diary for another day: dismiss after saving instead of switching tabs.
    let isSheet: Bool

    // MARK: Draft — raw inputs
    // `foods` only keeps food chips from older check-ins; the form now asks
    // about the model triggers (alcohol, cheese / chocolate…) directly.

    var sleepHours: Double? { didSet { clearAnswers(.sleepDeprivation, .oversleep) } }
    var stress: StressLevel? { didSet { clearAnswers(.stress) } }
    var waterCups: Int?
    var caffeineCups: Int? { didSet { clearAnswers(.caffeine) } }
    var tookPreventative = false
    var medications: [MedicationDraft] = []
    var foods: Set<String> = [] { didSet { clearAnswers(.alcohol) } }
    private(set) var foodItems: [FoodItem: Bool] = [:]
    var activity: ActivityLevel? { didSet { clearAnswers(.exercise) } }
    var nicotine: Bool? { didSet { clearAnswers(.smoking) } }
    var cyclePhase: CyclePhase? { didSet { clearAnswers(.hormonalChange) } }

    // MARK: Draft — answers

    private(set) var explicit: [StandardTrigger: Bool] = [:]
    private(set) var custom: [String: Bool] = [:]
    private(set) var weatherSource: TriggerSource?
    private(set) var weatherSummary: String?

    // MARK: Screen state

    private(set) var customTriggers: [CustomTrigger] = []
    /// An episode covers this day. Saving without one records "no migraine".
    private(set) var hasEpisodeToday = false
    /// The episode covering this day, opened by the migraine switch / button.
    private(set) var episodeForDay: MigraineEpisode?
    var showsEpisodeForm = false
    var confirmsEpisodeRemoval = false
    private(set) var weather: WeatherState = .idle
    var isEditingWeather = false
    var showsAddTrigger = false
    private(set) var didSave = false
    /// Set after saving in a sheet; the view dismisses itself.
    private(set) var shouldDismiss = false
    private var isLoading = false

    private let dependencies: AppDependencies

    init(dependencies: AppDependencies, dayKey: String = LocalDay.todayKey, isSheet: Bool = false) {
        self.dependencies = dependencies
        self.dayKey = dayKey
        self.isSheet = isSheet
    }

    var isToday: Bool { dayKey == LocalDay.todayKey }

    /// Male users aren't asked about the menstrual cycle. The hormonal change
    /// chip stays, so the model trigger is still answered once.
    var asksCyclePhase: Bool { dependencies.store.profile()?.sex != "Male" }

    var subtitle: String {
        isToday ? "Trigger tracking form" : (LocalDay.date(from: dayKey) ?? .now).formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    // MARK: Loading

    /// Fills the draft from the saved check-in (if any).
    func load() {
        isLoading = true
        defer { isLoading = false }
        let store = dependencies.store
        refreshLists()

        guard let checkIn = store.checkIn(for: dayKey) else { return }
        sleepHours = checkIn.sleepHours
        stress = checkIn.stress
        waterCups = checkIn.waterCups
        caffeineCups = checkIn.caffeineCups
        tookPreventative = checkIn.tookPreventativeMeds
        medications = checkIn.preventativeMeds.map { MedicationDraft(name: $0.name, dosage: $0.dosage) }
        // Old Cheese / Chocolate food chips now live in `foodItems`.
        foods = Set(checkIn.foodTriggers).subtracting(TriggerMapper.cheeseChocolateFoods)
        foodItems = checkIn.foodItems
        activity = checkIn.activity
        nicotine = checkIn.nicotine
        cyclePhase = asksCyclePhase ? checkIn.cyclePhase : nil
        explicit = checkIn.mapperInput.explicit
        custom = checkIn.customTriggerValues
        weatherSource = checkIn.weatherSource
        weatherSummary = checkIn.weatherSummary
    }

    /// Custom triggers shown inside the section of their category. "Other"
    /// ones go to the "Your Triggers" card.
    func customTriggers(in category: TriggerCategory) -> [CustomTrigger] {
        customTriggers.filter { $0.category == category }
    }

    /// Updates the custom trigger chips and episode flag without touching the draft.
    func refreshLists() {
        let store = dependencies.store
        customTriggers = store.customTriggers().filter(\.showsInQuickTriggers)
        episodeForDay = store.episodes().first { $0.dayKeys.contains(dayKey) }
        hasEpisodeToday = episodeForDay != nil
    }

    // MARK: Migraine

    /// The "Migraine today" switch. On opens the episode form; off with an
    /// episode asks before removing it.
    var migraineSwitch: Bool {
        get { hasEpisodeToday }
        set {
            if newValue, !hasEpisodeToday {
                showsEpisodeForm = true
            } else if !newValue, hasEpisodeToday {
                confirmsEpisodeRemoval = true
            }
        }
    }

    /// Start time for a new episode logged from this form: now for today,
    /// the morning of a past day otherwise.
    var episodeStartDate: Date {
        if isToday { return .now }
        let day = LocalDay.date(from: dayKey) ?? .now
        return Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
    }

    func removeEpisode() {
        guard let episodeForDay else { return }
        let store = dependencies.store
        for key in episodeForDay.dayKeys { store.checkInOrCreate(for: key).touch() }
        store.deleteEpisode(episodeForDay)
        dependencies.sync.requestSync()
        refreshLists()
    }

    /// Asks the server for today's weather suggestion, unless already answered.
    func loadWeatherSuggestion() async {
        guard explicit[.weatherChange] == nil, case .idle = weather else { return }
        weather = .loading
        do {
            let suggestion = try await dependencies.weather.suggestion(for: dayKey)
            weather = suggestion.suggested == nil ? .unavailable : .suggestion(suggestion)
        } catch {
            weather = .unavailable
        }
    }

    // MARK: Trigger chips

    private var mapperInput: TriggerMapper.Input {
        TriggerMapper.Input(
            sleepHours: sleepHours,
            stress: stress,
            waterCups: waterCups,
            caffeineCups: caffeineCups,
            foods: foods,
            foodItems: foodItems,
            activity: activity,
            nicotine: nicotine,
            cyclePhase: cyclePhase,
            explicit: explicit,
            weatherSource: weatherSource,
            custom: custom
        )
    }

    /// What a chip shows: the user's answer, else the value derived from the inputs.
    func value(for trigger: StandardTrigger) -> Bool? {
        if trigger == .smoking { return nicotine }
        return TriggerMapper.effectiveValue(for: trigger, mapperInput)
    }

    /// True when the chip value comes from another input, not a tap.
    func isDerived(_ trigger: StandardTrigger) -> Bool {
        trigger != .smoking && explicit[trigger] == nil && value(for: trigger) != nil
    }

    /// One cycle for every chip; the answer beats the derived value.
    /// See `TriState.nextAnswer(explicit:derived:)`.
    func cycle(_ trigger: StandardTrigger) {
        if trigger == .smoking {
            nicotine = TriState.next(after: nicotine)
            return
        }
        explicit[trigger] = TriState.nextAnswer(
            explicit: explicit[trigger],
            derived: TriggerMapper.derivedValue(for: trigger, mapperInput)
        )
        if trigger == .weatherChange { weatherSource = explicit[trigger] == nil ? nil : .manual }
    }

    func value(forCustom id: String) -> Bool? { custom[id] }

    func value(forFood item: FoodItem) -> Bool? { foodItems[item] }

    func cycleFood(_ item: FoodItem) {
        foodItems[item] = TriState.next(after: foodItems[item])
    }

    func cycleCustom(_ id: String) {
        custom[id] = TriState.next(after: custom[id])
    }

    /// Answers "No" for every trigger that is still unknown.
    func markRestAsNo() {
        for item in FoodItem.allCases where foodItems[item] == nil {
            foodItems[item] = false
        }
        for trigger in StandardTrigger.allCases where value(for: trigger) == nil {
            if trigger == .smoking {
                nicotine = false
            } else {
                explicit[trigger] = false
                if trigger == .weatherChange { weatherSource = .manual }
            }
        }
        for trigger in customTriggers where custom[trigger.triggerID] == nil {
            custom[trigger.triggerID] = false
        }
    }

    var unknownCount: Int {
        StandardTrigger.allCases.filter { $0 != FoodItem.modelTrigger && value(for: $0) == nil }.count
            + FoodItem.allCases.filter { foodItems[$0] == nil }.count
            + customTriggers.filter { custom[$0.triggerID] == nil }.count
    }

    // MARK: Weather

    var weatherAnswer: Bool? { explicit[.weatherChange] }

    /// "OK" on the suggestion card.
    func confirmWeatherSuggestion() {
        guard case let .suggestion(suggestion) = weather, let suggested = suggestion.suggested else { return }
        explicit[.weatherChange] = suggested == 1
        weatherSource = .autoConfirmed
        weatherSummary = WeatherService.evidenceText(suggestion.evidence)
        isEditingWeather = false
    }

    /// A Yes/No answer typed by the user (after "Edit", or with no suggestion).
    func answerWeather(_ changed: Bool) {
        explicit[.weatherChange] = changed
        if case let .suggestion(suggestion) = weather {
            weatherSource = .autoEdited
            weatherSummary = WeatherService.evidenceText(suggestion.evidence)
        } else {
            weatherSource = .manual
            weatherSummary = nil
        }
        isEditingWeather = false
    }

    func clearWeatherAnswer() {
        explicit[.weatherChange] = nil
        weatherSource = nil
        weatherSummary = nil
        isEditingWeather = false
    }

    // MARK: Personal numeric model (v16)

    /// Caption under the sleep / stress inputs: are the exact values used yet?
    func numericCaption(for input: NumericInput) -> String {
        let what = input == .sleepHours ? "hours" : "level"
        switch dependencies.forecast.forecast?.personalization(input)?.status {
        case .active?: return "Your personal model also uses the exact \(what)."
        default: return "Exact \(what) are used once your personal model is active."
        }
    }

    // MARK: Sync conflicts

    var conflictMessage: String? { dependencies.sync.lastConflict?.message }
    var conflictID: UUID? { dependencies.sync.lastConflict?.id }

    func dismissConflict() {
        dependencies.sync.dismissConflict()
    }

    /// The server replaced this day with a newer copy: show that, not the old draft.
    func reloadAfterConflict() {
        guard let conflict = dependencies.sync.lastConflict, conflict.dayKeys.contains(dayKey) else { return }
        explicit = [:]
        custom = [:]
        foodItems = [:]
        load()
    }

    // MARK: Stress and medication helpers

    func selectStress(_ level: StressLevel) {
        stress = stress == level ? nil : level
    }

    func selectCyclePhase(_ phase: CyclePhase) {
        cyclePhase = cyclePhase == phase ? nil : phase
    }

    func selectActivity(_ level: ActivityLevel) {
        activity = activity == level ? nil : level
    }

    func addMedication() {
        medications.append(MedicationDraft(name: "", dosage: ""))
    }

    func removeMedication(_ id: UUID) {
        medications.removeAll { $0.id == id }
    }

    // MARK: Save

    func save() {
        let store = dependencies.store
        let checkIn = store.checkInOrCreate(for: dayKey)

        checkIn.sleepHours = sleepHours
        checkIn.stress = stress
        checkIn.waterCups = waterCups
        checkIn.caffeineCups = caffeineCups
        checkIn.foodTriggers = foods.sorted()
        checkIn.activity = activity
        checkIn.nicotine = nicotine
        checkIn.cyclePhase = cyclePhase
        checkIn.explicitTriggers = Dictionary(uniqueKeysWithValues: explicit
            .filter { $0.key != FoodItem.modelTrigger }
            .map { ($0.key.rawValue, $0.value) })
        checkIn.foodItems = foodItems
        checkIn.customTriggerValues = custom
        checkIn.weatherSource = explicit[.weatherChange] == nil ? nil : weatherSource
        checkIn.weatherSummary = weatherSummary
        // A saved check-in without an episode answers "no migraine that day".
        checkIn.migraineConfirmedNone = !hasEpisodeToday

        // Preventative meds are stored as doses on the check-in.
        let rows = tookPreventative
            ? medications.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
            : []
        checkIn.tookPreventativeMeds = tookPreventative
        for dose in checkIn.preventativeMeds { store.context.delete(dose) }
        checkIn.preventativeMeds = rows.map { row in
            let dose = MedicationDose(
                name: row.name.trimmingCharacters(in: .whitespaces),
                dosage: row.dosage.trimmingCharacters(in: .whitespaces),
                takenAt: checkIn.date,
                isPreventative: true
            )
            store.context.insert(dose)
            return dose
        }

        store.ensureBuiltInTriggers()
        store.recomputeModelValues(for: checkIn)
        checkIn.touch()
        store.reconcileMigraineDays()
        store.save()
        dependencies.sync.requestSync()

        didSave = true
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            didSave = false
            if isSheet {
                shouldDismiss = true
            } else {
                dependencies.appState.selectedTab = .today
            }
        }
    }

    // MARK: Private

    private func clearAnswers(_ triggers: StandardTrigger...) {
        guard !isLoading else { return }
        for trigger in triggers { explicit[trigger] = nil }
    }
}
