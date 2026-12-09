import SwiftUI

/// A chord to show on the app's one small chord card (Andrei, 2026-12-09), as the Reference's chord card takes it: its root
/// ("step", "alter") and chord ("type"), with its step and role in the key when the engine named them ("i · тоника").
struct ChordCardRequest: Equatable, Sendable {
    var step: Int
    var alter: Int
    var type: String
    var role: String?
}

/// The chord card as the screens that name a chord see it: the Workspace, which knows the Reference, gives the card
/// (`ChordGlance`), and the Assistant's answers read it from the environment, so their folder names none of it. Nil where
/// no screen gave one: the chord is then shown by its line alone.
struct ChordCard {
    var card: (@MainActor (ChordCardRequest) -> AnyView)?
}

private struct ChordCardKey: EnvironmentKey {
    static var defaultValue: ChordCard { ChordCard() }
}

extension EnvironmentValues {
    var chordCard: ChordCard {
        get { self[ChordCardKey.self] }
        set { self[ChordCardKey.self] = newValue }
    }
}
