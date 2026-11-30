import Foundation
import SwiftData

/// A personal trigger the user added (or the built-in "dehydration").
/// The model learns its weight per user once there is enough data.
@Model
final class CustomTrigger {
    /// Stable ASCII ID shared with the server (`[A-Za-z0-9_-]`). The display
    /// `name` can change; this never does.
    @Attribute(.unique) var triggerID: String
    var name: String
    var categoryRaw: String
    var iconName: String
    var notes: String
    /// Surfaces the trigger on the daily check-in form.
    var showsInQuickTriggers: Bool
    /// Derived automatically (dehydration) — not shown as a chip.
    var isBuiltIn: Bool
    var archived: Bool
    var createdAt: Date

    /// The server already knows this trigger (so we PATCH instead of POST).
    var existsOnServer: Bool
    var needsSync: Bool

    init(
        triggerID: String,
        name: String,
        category: TriggerCategory = .environment,
        iconName: String = "sun.max",
        notes: String = "",
        showsInQuickTriggers: Bool = true,
        isBuiltIn: Bool = false,
        createdAt: Date = .now
    ) {
        self.triggerID = triggerID
        self.name = name
        self.categoryRaw = category.rawValue
        self.iconName = iconName
        self.notes = notes
        self.showsInQuickTriggers = showsInQuickTriggers
        self.isBuiltIn = isBuiltIn
        self.archived = false
        self.createdAt = createdAt
        self.existsOnServer = false
        self.needsSync = true
    }

    var category: TriggerCategory {
        get { TriggerCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    /// Builds an ASCII ID from a display name: "Bright lights" → "bright-lights-3fa2".
    static func makeID(from name: String) -> String {
        let slug = name
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .init(identifier: "en_US_POSIX"))
            .lowercased()
            .map { $0.isASCII && ($0.isLetter || $0.isNumber) ? String($0) : "-" }
            .joined()
            .split(separator: "-")
            .joined(separator: "-")
        let suffix = UUID().uuidString.prefix(4).lowercased()
        let base = slug.isEmpty ? "trigger" : String(slug.prefix(40))
        return "\(base)-\(suffix)"
    }
}
