import SwiftUI

/// «Мои наблюдения» of the library (brief 4.14.9; canvas B-155): what is shown, the observation being written, and one
/// deleted that «Вернуть» can still put back. The observations are their file's (`ObservationsRecord`); this holds the
/// last answer. Only the musician writes here: nothing is proposed, counted or graded.
@MainActor
final class PolkaLibraryObservationsModel: ObservableObject {
    enum Shown: Equatable {
        case loading
        /// The observations, the latest first; `readOnly` when a later build saved them.
        case list([OwnObservation], readOnly: Bool)
        /// The file is there and cannot be read: nothing is written over it.
        case unreadable
    }

    /// What the dialog writes: a new observation, heard from its start where `byVoice`, or one there in other words.
    enum Writing: Equatable {
        case new(byVoice: Bool)
        case edit(OwnObservation)
    }

    @Published private(set) var shown = Shown.loading
    @Published var writing: Writing?
    /// The words the dialog opens with when they were left unsaved (`PolkaLibraryObservationDraft`); nil otherwise.
    private(set) var unsaved: String?
    /// The notice over the list.
    let told = PolkaTold()

    private let text: UIText
    private let defaults: UserDefaults
    /// The record of the environment's folder now (Main's or Test's).
    private let record: @MainActor () -> ObservationsRecord
    /// The observation deleted last, whole, and the notice whose «Вернуть» puts it back.
    private var removed: (notice: UUID, entry: [String: Any])?
    /// How many edits were made: a reading begun before one is out of date after it.
    private var edits = 0

    init(text: UIText, defaults: UserDefaults = .standard, record: @escaping @MainActor () -> ObservationsRecord = { ObservationsRecord(folder: ProjectFiles.folder) }) {
        self.text = text
        self.defaults = defaults
        self.record = record
    }

    func load() async {
        let before = edits
        let read = await record().observations()
        guard edits == before else { return }
        shown = read.map { Shown.list($0.observations, readOnly: $0.readOnly) } ?? .unreadable
        if let read, !read.readOnly { writeOn(read.observations) }
    }

    /// The dialog opens again with the words left unsaved; those of an observation no longer there are a new one's.
    private func writeOn(_ observations: [OwnObservation]) {
        guard writing == nil, let draft = PolkaLibraryObservationDraft.kept(in: defaults) else { return }
        unsaved = draft.words
        writing = observations.first { $0.id == draft.id }.map(Writing.edit) ?? .new(byVoice: false)
    }

    /// The dialog's words as they change, kept until they are saved or dropped; those that change nothing are not.
    func keep(_ words: String) {
        var edited: OwnObservation?
        if case .edit(let observation) = writing { edited = observation }
        let changed = Self.writes(words) && words != edited?.text
        PolkaLibraryObservationDraft.keep(changed ? PolkaLibraryObservationDraft(id: edited?.id, words: words) : nil, in: defaults)
    }

    /// The dialog closed, its words saved or dropped.
    func close() {
        PolkaLibraryObservationDraft.keep(nil, in: defaults)
        unsaved = nil
        writing = nil
    }

    /// Whether `words` are something to write.
    static func writes(_ words: String) -> Bool {
        words.contains { !$0.isWhitespace }
    }

    /// The dialog's words written, and the dialog closed; false when they were not, for the dialog to keep them and say so.
    func save(_ words: String) async -> Bool {
        let list: [OwnObservation]?
        switch writing {
        case .new: list = await record().add(words)
        case .edit(let observation): list = await record().edit(observation.id, words)
        case nil: return false
        }
        guard let list else { return false }
        take(list)
        close()
        return true
    }

    /// Deleted at once, told with «Вернуть» (E-observations-6).
    func delete(_ observation: OwnObservation) async {
        guard let done = await record().delete(observation.id) else { return tell("polkaLibrary.observations.told.notDeleted") }
        take(done.left)
        tell("polkaLibrary.observations.told.deleted", bringsBack: done.removed)
    }

    /// Whether the notice `id` can put an observation back.
    func bringsBack(_ id: UUID) -> Bool {
        removed?.notice == id
    }

    /// «Вернуть»: the observation deleted last put back as it was; it can be tried again when that failed.
    func bringBack() async {
        guard let entry = removed?.entry else { return }
        removed = nil
        told.close()
        guard let list = await record().restore(entry) else {
            return tell("polkaLibrary.observations.told.notBack", bringsBack: entry)
        }
        take(list)
        tell("polkaLibrary.observations.told.back")
    }

    private func take(_ list: [OwnObservation]) {
        edits += 1
        shown = .list(list, readOnly: false)
    }

    private func tell(_ key: String, bringsBack entry: [String: Any]? = nil) {
        let notice = PolkaSessionNotice(text: text[key])
        removed = entry.map { (notice.id, $0) }
        told.show(notice)
    }
}
