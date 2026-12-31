import Combine
import Foundation

/// «Как устроена» of the open piece (brief 4.7.1, 4.7.8; canvas VP-01…VP-04, VP-10…VP-12, O-06): the one owner of what music-core says of it (`answer`, `count`),
/// of the app's version of the sections (`guess`), of the bars coloured over the notes (`tint`) and of what of them sounds (`alone`). It reads while
/// the whole piece shows, again after each change of the musician's own sections or key (`own`) and in another key. What it
/// takes of the app's version becomes theirs, a step they can take back.
@MainActor
final class PolkaStructure: ObservableObject {
    /// Which bars are coloured, and which are heard.
    enum Tint: String { case new, repeats }

    @Published private(set) var answer: StructureAnswer?
    /// nil until it is counted.
    @Published private(set) var count: StructureCount?
    /// nil while there is none.
    @Published private(set) var guess: SectionGuessAnswer?
    @Published private(set) var tint: Tint?
    /// «Как посчитано» is open.
    @Published var explained = false
    let own: PolkaOwnReading
    let marking: PolkaSectionMarking
    let alone: PolkaHeardAlone<Tint>
    /// A bar the musician asked to see: the whole piece scrolls to it.
    let looked = PassthroughSubject<Double, Never>()
    private let piece: OpenPiece
    private let core: PieceCore
    private let player: Player
    /// The whole piece shows.
    private var shows = false
    private var reading: Task<Void, Never>?
    /// A change is on its way: another touch of its button waits for what it made.
    private var changing = false
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, player: Player) {
        self.piece = piece
        core = PieceCore(piece: piece.id)
        self.player = player
        own = PolkaOwnReading(piece: piece, player: player)
        marking = PolkaSectionMarking(own: own, player: player)
        alone = PolkaHeardAlone(player: player)
    }

    /// Follows the musician's own sections, the key shown and the player. Once, from the session's `wire`; `told` shows a refusal in music-core's words, and
    /// lets go of the way back of a version taken once another change is made.
    func wire(told: PolkaTold) {
        alone.wire()
        own.refused = { [weak told] in told?.show(PolkaSessionNotice(text: $0)) }
        own.$changes.dropFirst().sink { [weak told] _ in told?.close(offering: .undoSections) }.store(in: &following)
        own.$changes.dropFirst().map { _ in () }
            .merge(with: player.$sound.map(\.semitones).removeDuplicates().dropFirst().map { _ in () }).receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.read() }.store(in: &following)
    }

    // MARK: - What the screen tells

    /// The whole piece came or went.
    func whole(shows: Bool) {
        self.shows = shows
        if shows {
            read()
        } else {
            marking.end()
            silence()
        }
    }

    /// The screen's panel is another: a panel ends the marking, and only «Как устроена» sounds its bars.
    func panel(_ open: PolkaPieceScreen.Panel?) {
        if open != nil { marking.end() }
        if open != .structure { silence() }
    }

    private func silence() {
        alone.forget()
        if let sounding = alone.sounding { alone.press(sounding) { [] } }
    }

    /// Reads it all again, the bars as they are meanwhile; what the notes state is told before the rest is counted. Changes `answer`, `count`, `guess` and the own sections.
    private func read() {
        guard shows else { return }
        reading?.cancel()
        reading = Task { [weak self, core] in
            guard let self else { return }
            let semitones = player.sound.semitones
            await own.read()
            guard !Task.isCancelled, let now = await core.structure(semitones: semitones), !Task.isCancelled else { return }
            answer = now
            guard let counted = await core.structureCount(), !Task.isCancelled else { return }
            let version = counted.guess ? await core.sectionGuess(semitones: semitones) : nil
            guard !Task.isCancelled else { return }
            count = counted
            guess = version
        }
    }

    // MARK: - What the musician does

    /// «Новое» or «Повторы» touched: its bars are coloured in the notes, a second touch takes the colour off.
    func touch(_ tint: Tint) {
        silence()
        self.tint = self.tint == tint ? nil : tint
    }

    /// The Play beside the count: the bars coloured, one stretch after another, once.
    func hear() {
        guard let tint, let places = places(of: tint) else { return }
        alone.press(tint) { [core, player] in
            guard let written = await core.playback(player.sound.request).value else { return [] }
            let notes = PlaybackScore(written).notes
            return places.map { PolkaHeardAlone<Tint>.Pass($0.ticks, of: notes) }.filter { !$0.notes.isEmpty }
        }
    }

    /// The bars `tint` colours; nil before they are counted.
    func places(of tint: Tint) -> [StructureAnswer.Stretch]? {
        guard let novelty = count?.novelty else { return nil }
        return tint == .new ? novelty.newPlaces : novelty.repeatPlaces
    }

    /// The key the musician says the piece is in.
    func name(_ key: StructureAnswer.NamedKey) { change(["key": ["fifths": key.fifths, "mode": key.mode]]) }

    /// Whether the app's sections are there to take as they are: only while the musician has none of their own, which a whole version would run over.
    var takesWhole: Bool { own.sections.isEmpty }

    /// A section of the app's version taken, with its letter for a name.
    func take(_ section: SectionGuessAnswer.Section) {
        guard takesWhole else { return }
        change(["section": Self.fields(section)])
    }

    /// All of them; `taken` once they are the musician's.
    func takeAll(_ taken: @escaping () -> Void) {
        guard takesWhole, let guess else { return }
        change(["sections": ["places": guess.sections.map(Self.fields)]], then: taken)
    }

    /// The edge the app's version puts elsewhere: the musician's own section goes there and keeps its name; a section they have not is taken.
    func take(_ difference: SectionGuessAnswer.Difference) {
        if let was = difference.was {
            guard own.sections.contains(where: { $0.onset == was }) else { return }
            change(["sectionEdge": ["from": was, "to": difference.onset]])
        } else {
            change(["section": ["onset": difference.onset, "end": difference.end, "name": difference.letter]])
        }
    }

    /// The change to the sections last made taken back.
    func undo() { Task { await own.step(redo: false) } }

    private func change(_ fields: [String: Any], then: @escaping () -> Void = {}) {
        guard !changing, piece.triesChange() else { return }
        changing = true
        Task {
            let done = await own.edit(fields)
            changing = false
            if done { then() }
        }
    }

    private static func fields(_ section: SectionGuessAnswer.Section) -> [String: Any] {
        ["onset": section.onset, "end": section.end, "name": section.letter]
    }
}
