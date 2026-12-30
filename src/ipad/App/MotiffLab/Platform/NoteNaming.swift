import Combine
import Foundation

/// «Как называть ноты» (canvas B-135): by letters, C D E, or «до ре ми»; one choice for all the app, music-core's setting
/// (`DeviceSettings`). music-core writes the names; this says which way is chosen and tells of a change.
enum NoteNaming: String, CaseIterable, Sendable {
    case letters, syllables

    static let setting = "notes.naming"

    /// The way the settings `values` say; by letters where they say nothing.
    init(_ values: [String: String]) {
        self = values[Self.setting].flatMap { NoteNaming(rawValue: $0) } ?? .letters
    }

    /// The way kept on this iPad, before the settings are read too: a piece is opened with it.
    static func kept(in store: UserDefaults = .standard) -> NoteNaming {
        NoteNaming(store.dictionary(forKey: DeviceSettings.storeKey) as? [String: String] ?? [:])
    }

    /// Another way chosen, told once each time.
    @MainActor
    static var changes: AnyPublisher<NoteNaming, Never> {
        DeviceSettings.shared.$values.map { NoteNaming($0) }.removeDuplicates().dropFirst().eraseToAnyPublisher()
    }
}
