import Foundation

/// Yes / No / unknown answers. `nil` is "unknown" and is never sent as 0.
enum TriState {
    /// The chip cycle: unknown → Yes → No → unknown.
    static func next(after value: Bool?) -> Bool? {
        switch value {
        case nil: true
        case true?: false
        case false?: nil
        }
    }

    /// The next chip answer when another input may already give a value.
    ///
    /// The answer beats the derived value, and every tap changes what the
    /// chip shows: with nothing derived it is unknown → Yes → No → unknown;
    /// with a derived value it flips between that value ("auto") and the
    /// opposite answer. So a derived No can always be set to Yes.
    static func nextAnswer(explicit: Bool?, derived: Bool?) -> Bool? {
        let next = TriState.next(after: explicit)
        guard let derived, next == derived else { return next }
        return explicit == nil ? !derived : nil
    }
}
