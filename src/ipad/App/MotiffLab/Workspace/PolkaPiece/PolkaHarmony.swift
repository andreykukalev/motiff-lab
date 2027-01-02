import Combine
import Foundation

/// «Гармония и строение» of the chosen place (brief 4.6.6, 4.7.17; canvas B-03, O-05): the one owner of what music-core says of it (`read`):
/// its keys, where its harmony goes, where that and its music are heard again, and the places with the same notes as a chord the
/// musician said. It reads while its panel or the sheet of a chord (`chord`) is open, again as the place, the key shown or the musician's own
/// reading change, and then has what rests on the chords elsewhere read anew. What is said of the place is the app's guess; what the
/// musician said of a chord is a fact (decision record 0046).
@MainActor
final class PolkaHarmony: ObservableObject {
    struct Read: Equatable {
        let ticks: Range<Double>
        let keys: [PlaceKeyAnswer.Key]
        /// The others the piece's own key may be changed for; none while the musician named none.
        let otherKeys: [StructureAnswer.NamedKey]
        /// «Куда идёт гармония», «Где ещё этот ход» and «Где это ещё звучит»; nil where the app has no answer.
        let goes: AssistantAnswer?
        let again: AssistantAnswer?
        let returns: AssistantAnswer?
        let same: [SameNotes]
    }

    /// The other places with the notes of a chord the musician said.
    struct SameNotes: Equatable, Identifiable {
        let onset: Double
        let own: OwnChordAnswer.Own
        let sheet: OwnChordAnswer

        var id: Double { onset }
    }

    /// nil before it is read and with no place.
    @Published private(set) var read: Read?
    let chord: PolkaOwnChord
    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private let own: PolkaOwnReading
    private var shows = false
    private weak var chords: PolkaChordRound?
    private var reading: Task<Void, Never>?
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, own: PolkaOwnReading) {
        self.piece = piece
        self.score = score
        self.player = player
        self.own = own
        chord = PolkaOwnChord(piece: piece, player: player, own: own)
    }

    /// Follows the place, the key shown and the musician's own reading, whose change `chords` and `playNow` read too. Once, from the session's `wire`.
    func wire(chords: PolkaChordRound, playNow: PolkaPlayNow) {
        self.chords = chords
        // On the next turn: what changed is set by then.
        score.selectionModel.$selection.removeDuplicates().map { _ in () }
            .merge(with: player.$sound.map(\.semitones).removeDuplicates().dropFirst().map { _ in () }, own.$changes.dropFirst().map { _ in () })
            .receive(on: DispatchQueue.main).sink { [weak self] in self?.follow() }.store(in: &following)
        own.$changes.dropFirst().receive(on: DispatchQueue.main).sink { [weak chords, weak playNow] _ in
            chords?.readAgain()
            playNow?.readAgain()
        }.store(in: &following)
    }

    /// Its panel, or the sheet of a chord, opened or closed: its chords stand over the notes meanwhile. Changes what the page shows.
    func show(_ shows: Bool) {
        guard shows != self.shows else { return }
        self.shows = shows
        chords?.watch(.harmony, marks: shows ? true : nil)
        follow()
    }

    private func follow() {
        reading?.cancel()
        guard shows, let chosen = score.selectionModel.selection else {
            read = nil
            return
        }
        let ticks = chosen.onset..<chosen.end
        if read?.ticks != ticks { read = nil }
        reading = Task { [weak self] in await self?.take(ticks) }
    }

    private func take(_ ticks: Range<Double>) async {
        let (core, semitones) = (PieceCore(piece: piece.id), player.sound.semitones)
        let calls = HarmonyCalls(core: core)
        await own.read()
        let keys = await calls.keys(of: ticks, semitones: semitones)?.keys ?? []
        let named = keys.contains { $0.state == .own } ? await StructureCalls(core: core).structure(semitones: semitones)?.printed.key : nil
        let ready: PieceCore.Answer<AssistantReadyAnswer> = await core.readyQuestions(about: [ticks])
        var same: [SameNotes] = []
        for said in own.chords where said.ticks.overlaps(ticks) && !Task.isCancelled {
            guard let sheet = await calls.chord(at: said.ticks, semitones: semitones), let chord = sheet.own, !sheet.same.isEmpty,
                  // The same notes with the same chord twice in the place have the same others.
                  !same.contains(where: { $0.own.chord == chord.chord && $0.sheet.notes == sheet.notes }) else { continue }
            same.append(SameNotes(onset: said.onset, own: chord, sheet: sheet))
        }
        guard !Task.isCancelled else { return }
        func answer(_ id: PolkaReadyQuestion) -> AssistantAnswer? { ready.value?.questions.first { $0.id == id.rawValue }?.answer }
        read = Read(ticks: ticks, keys: keys, otherKeys: named?.others ?? [], goes: answer(.harmony), again: answer(.sameHarmony), returns: answer(.returns), same: same)
    }
}

/// The app's own questions about a place whose answers «Гармония и строение» shows too (`AssistantReadyQuestion.id`).
enum PolkaReadyQuestion: String {
    case harmony = "place.harmony"
    case sameHarmony = "place.sameHarmony"
    case returns = "place.returns"
}
