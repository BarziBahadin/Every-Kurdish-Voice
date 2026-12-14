import Foundation

/// Who the main screen shows before setup links any family roles. Pure, so it can be checked on the Mac.
enum FamilyPicker {
    /// Contacts saved with a family word («دایکم», «Diya min»), in family order (mother, father, son…).
    /// Never other contacts: no strangers on the main screen.
    static func pick<T>(_ contacts: [T], limit: Int = 6, name: (T) -> String) -> [T] {
        let ranked = contacts.compactMap { contact in
            CallMatcher.relation(in: name(contact)).flatMap { CallMatcher.relations.firstIndex(of: $0) }.map { ($0, contact) }
        }
        return Array(ranked.sorted { $0.0 < $1.0 }.map(\.1).prefix(limit))
    }
}
