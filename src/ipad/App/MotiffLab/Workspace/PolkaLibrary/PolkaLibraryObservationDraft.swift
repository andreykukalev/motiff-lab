import Foundation

/// The words of an observation while they are written, kept on this iPad until they are saved or dropped («Отмена»), so
/// that an app ended meanwhile (the iPad ends it when the microphone is allowed in Settings) or a piece opening over the
/// library loses none of them (E-observations-8). One for each environment, as the observations' file is.
struct PolkaLibraryObservationDraft: Codable, Equatable {
    /// The observation they change; nil for a new one.
    var id: String?
    var words: String

    private static var key: String { "ml-observation-draft." + EnvironmentSetup.current().rawValue }

    static func kept(in defaults: UserDefaults) -> PolkaLibraryObservationDraft? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(PolkaLibraryObservationDraft.self, from: $0) }
    }

    /// Keeps the draft in place of the one before; nil keeps none.
    static func keep(_ draft: PolkaLibraryObservationDraft?, in defaults: UserDefaults) {
        defaults.set(draft.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }
}
