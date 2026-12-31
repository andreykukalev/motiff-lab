import Combine
import UIKit

/// The tries of the piece's drafts that stand in the piece in the place of what is written (brief 4.10.24; canvas B-34, B-38…B-40; #1148). The one
/// owner of which stand, as music-core keeps them in the piece's file; the notes' page, the map, the shelf, the list of drafts, the chords and
/// the fingers read it here. While none stands it says nothing. Where another try stands, or none any more, it has the notes shown
/// and their sound be those music-core has now (`follow`). Putting one in is the draft's sheet's (PolkaDraftTries).
@MainActor
final class PolkaStandingTries: ObservableObject {
    typealias Try = StandingTriesAnswer.Try

    /// From the piece's start on, never two over the same bars.
    @Published private(set) var tries: [Try] = []

    private let piece: OpenPiece
    private let sources: SourcesController
    private let text: UIText
    private weak var session: PolkaPieceSession?
    private var following: AnyCancellable?

    init(piece: OpenPiece, sources: SourcesController, text: UIText) {
        self.piece = piece
        self.sources = sources
        self.text = text
    }

    /// The screen the piece is on, whose notes have the tries from its opening on. Once, from the drafts' `wire`.
    func wire(_ session: PolkaPieceSession) {
        self.session = session
        session.score.fingering.tried = { [weak self] in self?.over($0) != nil }
        session.tools.chords.tried = { [weak self] in self?.over($0) != nil }
        session.tools.hiding.tried = { [weak self] in self?.over($0) != nil }
        // With the notes they stand in, not before them.
        following = session.score.renders.tells.sink { [weak self] in self?.tellPage() }
        Task { [weak session] in
            guard let now = await standing(), let session else { return }
            tries = now
            tellPage()
            // The place the piece was left at may have been chosen before they were read.
            guard !now.isEmpty else { return }
            session.tools.chords.readAgain()
            session.offers.playNow.readAgain()
            session.score.fingering.follow()
        }
    }

    /// The first try that stands anywhere in `place`.
    func over(_ place: Range<Double>) -> Try? { tries.first { $0.ticks.overlaps(place) } }

    /// Reads which stand after a change of a draft; the notes and their sound follow, or, where a try only has another name or number, its plate alone.
    func read() async {
        guard let now = await standing(), now != tries else { return }
        let others = now.map(\.notes) != tries.map(\.notes)
        tries = now
        if others { follow() } else { tellPage() }
    }

    /// Other notes stand in the piece than were shown: they are engraved in the place of those before, and what sounds and falls, the place
    /// chosen, its chords and its hidden notes are of them. The sound goes on.
    private func follow() {
        guard let session else { return }
        session.engrave { true }
        Task {
            await session.player.reload(piece: piece.id)
            session.tools.window.falling.roll.reload()
            session.tools.chords.readAgain()
            session.offers.playNow.readAgain()
            let model = session.score.selectionModel
            guard let place = model.selection else { return }
            await session.score.select(request: ScoreController.spanRequest(place.onset, place.end), step: false, byTool: model.took(place))
            session.tools.hiding.readAgain()
        }
    }

    private func standing() async -> [Try]? {
        await PieceCore(piece: piece.id).standingTries().value?.tries
    }

    // MARK: - What is written comes back

    /// The way back of a try that stands: what is written is in its place at once, and the try stays in its draft.
    func takeOut(_ one: Try) {
        guard piece.triesChange() else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task {
            guard await sources.change(.draftsTakeOut, ["draft": one.draft, "place": one.place]) != nil else {
                session?.show(PolkaSessionNotice(text: sources.status ?? text["polkaDraft.unread"]))
                return
            }
            sayWritten()
            await read()
        }
    }

    /// VoiceOver told that what is written is back, which the screen shows.
    func sayWritten() {
        UIAccessibility.post(notification: .announcement, argument: text["polkaTry.written"])
    }

    /// The draft is being deleted: its tries go from the piece at once. Answers which stood, for `putBack`.
    func leave(_ draft: String) async -> [Try] {
        let stood = tries.filter { $0.draft == draft }
        guard !stood.isEmpty, await sources.change(.draftsTakeOut, ["draft": draft]) != nil else { return [] }
        await read()
        return stood
    }

    /// The draft is not deleted after all: its tries stand again, but where another was put meanwhile.
    func putBack(_ stood: [Try]) async {
        for one in stood where over(one.ticks) == nil {
            await sources.change(.draftsPutIn, ["draft": one.draft, "place": one.place, "variant": one.variant, "now": SourcesController.now()])
        }
        await read()
    }

    // MARK: - The words

    /// «проба «тяжёлый бас»», «проба 2».
    func words(_ one: Try) -> String { Self.words(number: one.number, name: one.name, text) }

    nonisolated static func words(number: Int, name: String?, _ text: UIText) -> String {
        name.map { text.format("polkaTry.named", $0) } ?? text.format("polkaTry.numbered", String(number))
    }

    /// What VoiceOver says of its plate in the notes, which opens the draft.
    func opens(_ one: Try) -> String { text.format("polkaTry.opens", words(one)) }

    /// What VoiceOver hears of the map: «Во фразе 1 стоит проба», for each try by the musician's phrase it stands in, else by its bars.
    nonisolated static func `where`(_ tries: [Range<Double>], phrases: [PhraseUnit], beats: BarBeats, text: UIText) -> [String] {
        tries.map { tried in
            if let phrase = phrases.first(where: { $0.selectableOnset <= tried.lowerBound && tried.upperBound <= $0.selectableEnd }) {
                return text.format("polkaTry.map.phrase", String(phrase.number))
            }
            return [beats.address(of: tried)?.words(text), text["polkaTry.shelf"]].compactMap { $0 }.joined(separator: ": ")
        }
    }

    /// The page told which stand and what their plates say (ipad-page/page-tries.ts).
    private func tellPage() {
        let shown: [[String: Any]] = tries.map {
            ["onset": $0.onset, "end": $0.end, "word": text["polkaTry.word"], "name": $0.name ?? String($0.number), "open": opens($0), "back": text["polkaTry.back"]]
        }
        session?.score.scorePage.post(.tries, ["tries": shown])
    }
}
