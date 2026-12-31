import Combine
import Foundation

/// The hints to the recording's segment (brief 4.13.11; canvas ZV-18 to ZV-24): they narrow where the musician looks and leave the picking
/// up to them. One is open at a time, and stays so on the keyboard and the wave with the panel closed, until it is hidden or the segment
/// changes. The notes are the iPad's own hearing (`RecordingNotes`), asked for only while the panel shows or a hint is open; the hints are
/// music-core's (`recording.hints`). Nothing here is kept: the musician's own word is a bookmark's name.
@MainActor
final class RecordingHints: ObservableObject {
    enum Kind: String, CaseIterable, Sendable {
        case region, first, home, bass
    }

    /// What the hints are asked about: the segment, the semitones the sound is moved by, and what the musician named in the recording.
    struct Question: Equatable, Sendable {
        struct Name: Equatable, Sendable {
            let start: Int
            let end: Int
            let name: String
        }

        let stretch: Range<Int>
        var moved = 0
        var names: [Name] = []
    }

    /// The hints to the segment; nil until its notes were heard.
    @Published private(set) var answer: RecordingHintsAnswer?
    /// Why there is no answer; nil with one, and while music-core works it out.
    @Published private(set) var wait: RecordingNotes.State?
    @Published private(set) var open: Kind?
    /// The bass whose chord is open, by its start.
    @Published private(set) var bass: Int?

    private var notes: RecordingNotes?
    private var following: AnyCancellable?
    private var question: Question?
    /// The home the musician chose of two, by the segment, while the recording is open.
    private var homes: [Range<Int>: Int] = [:]
    /// The panel shows; the app is away or the screen has gone.
    private var shown = false, away = false
    /// The request last sent to music-core, and its answer on the way.
    private var asked: String?
    private var asking: Task<Void, Never>?
    private let core: @MainActor (String) async -> RecordingHintsAnswer?

    /// `core`: music-core's hints; the tests give their own.
    init(core: @escaping @MainActor (String) async -> RecordingHintsAnswer? = { await PieceCore.recordingHints($0) }) {
        self.core = core
    }

    /// The recording's sound has opened.
    func take(_ heard: RecordingNotes) {
        notes?.rest(.hints)
        notes = heard
        // On the next turn, when the change is made: a window heard, or why there are no more.
        following = heard.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in
            guard let self, works else { return }
            ask()
        }
        ask()
    }

    /// What the hints are asked about now; nil with no whole segment. Another segment closes the open hint.
    func look(_ now: Question?) {
        guard now != question else { return }
        if now?.stretch != question?.stretch {
            close()
            answer = nil
            wait = nil
            asked = nil
        }
        question = now
        ask()
    }

    /// The panel shows or has gone.
    func show(_ on: Bool) {
        shown = on
        ask()
    }

    func rest() {
        away = true
        ask()
    }

    func wake() {
        away = false
        ask()
    }

    /// «Показать» or «Спрятать» of a hint; it takes the place of the one open.
    func toggle(_ kind: Kind) {
        let opens = open != kind
        close()
        if opens { open = kind }
        ask()
    }

    /// A touch of a bass over the wave: its chord, or only the basses again.
    func toggle(bass start: Int) {
        bass = bass == start ? nil : start
    }

    /// «Дом A»: the musician's own home of the two; the same again takes it back.
    func choose(home: Int) {
        guard let stretch = question?.stretch else { return }
        homes[stretch] = homes[stretch] == home ? nil : home
        ask()
    }

    /// The bass whose chord is open.
    var place: RecordingHintsAnswer.Bass.Place? {
        open == .bass ? answer?.bass?.places.first { $0.startMs == bass } : nil
    }

    /// What the open hint marks on the keyboard; nil with none open.
    var marks: RecordingKeyMarks? {
        guard let open, let answer else { return nil }
        return RecordingKeyMarks(open, of: answer, chord: place)
    }

    /// The open hint in its words, for VoiceOver on the keyboard.
    var said: String? {
        switch open {
        case .region: answer?.region?.text
        case .first: answer?.first?.text
        case .home: answer?.home?.text
        case .bass: place?.chord ?? answer?.bass?.text
        case nil: nil
        }
    }

    private var works: Bool { !away && question != nil && (shown || open != nil) }

    private func close() {
        open = nil
        bass = nil
    }

    /// Asks the iPad for the segment's notes, and music-core for the hints to them once they are all heard, anew when what they stand on
    /// has changed; lets go of the hearing where no hint is wanted. Changes the wait and, later, the answer.
    private func ask() {
        guard let notes else { return }
        guard works, let question else { return notes.rest(.hints) }
        notes.look(at: question.stretch, for: .hints)
        guard let heard = notes.notes(in: question.stretch) else {
            wait = notes.state
            return
        }
        let request = facadeRequest(Self.fields(question, heard: heard, home: homes[question.stretch]))
        guard request != asked else { return }
        asked = request
        wait = nil
        asking?.cancel()
        asking = Task { [weak self, core] in
            let answer = await core(request)
            guard let self, asked == request else { return }
            take(answer)
        }
    }

    private func take(_ got: RecordingHintsAnswer?) {
        answer = got
        wait = got == nil ? .failed : nil
        if marks == nil { close() }
        if place == nil { bass = nil }
        if !works { notes?.rest(.hints) }
    }

    /// The request's fields (docs/facade-contract.md, `recording.hints`).
    static func fields(_ question: Question, heard: [HeardNote], home: Int?) -> [String: Any] {
        var fields: [String: Any] = [
            "startMs": question.stretch.lowerBound, "endMs": question.stretch.upperBound, "moved": question.moved,
            "notes": heard.flatMap { [$0.key, $0.start, $0.end, $0.velocity] },
            "names": question.names.map { ["startMs": $0.start, "endMs": $0.end, "name": $0.name] as [String: Any] },
            "language": UIText.current.language, "naming": NoteNaming.kept().rawValue,
        ]
        fields["home"] = home
        return fields
    }
}
