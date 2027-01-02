import Combine
import Foundation

/// The drafts of the piece on the screen (brief 4.10; canvas B-28, B-34): a place taken into a new one, the list of them, and the one
/// open on its sheet over the notes (PolkaDraft). The one owner of the list and of which is open; music-core keeps the drafts themselves, in
/// the piece's file (SourcesController). While the musician only plays and turns pages it asks and says nothing. A
/// draft deleted leaves the list at once and the file only when the way back is over, so «Вернуть» has nothing to restore.
@MainActor
final class PolkaDrafts: ObservableObject {
    /// A draft in the list: the bars it was taken from and how many tries it has.
    struct Listed: Identifiable, Equatable {
        let draft: SourceLayers.Draft
        let bars: BarSpan?
        let tries: Int

        var id: String { draft.id }
    }

    /// nil before they are read; the newest first.
    @Published private(set) var listed: [Listed]?
    /// The draft on the screen.
    @Published private(set) var open: PolkaDraft?
    /// The draft whose name is asked in a dialog.
    @Published var naming: SourceLayers.Draft?
    /// Why the last thing asked was not done, in words.
    @Published private(set) var refused: String?
    /// The notices of the open draft, on its own screen.
    let told = PolkaTold()
    /// What is done with the tries of the open draft.
    let tries: PolkaDraftTries
    /// Which of the drafts' tries stand in the piece.
    let standing: PolkaStandingTries
    /// What is shown on its sheet and not put there yet.
    let offers: PolkaDraftOffers
    /// «Открыть запись»: the screen of a recording of the piece, over the notes; set by the piece's screen.
    var opensRecording: ((String) -> Void)?

    private let text: UIText
    private let sources: SourcesController
    private weak var session: PolkaPieceSession?
    /// Deleted by the musician and still in the file, with its tries that stood in the piece: until «Вернуть» is over.
    private var leaving: (draft: SourceLayers.Draft, stood: [PolkaStandingTries.Try])?
    /// Its going from the file, which everyone who asks for it waits for.
    private var going: Task<Void, Never>?
    private var following: AnyCancellable?

    init(piece: OpenPiece, text: UIText) {
        self.text = text
        sources = SourcesController(piece: piece.id, file: piece.file)
        standing = PolkaStandingTries(piece: piece, sources: sources, text: text)
        tries = PolkaDraftTries(piece: piece, sources: sources, standing: standing, told: told, text: text)
        offers = PolkaDraftOffers(piece: piece.id, tries: tries)
    }

    /// The screen the drafts are of. Once, from the session's `wire`.
    func wire(_ session: PolkaPieceSession) {
        self.session = session
        standing.wire(session)
        PieceFileKeeper.shared.keep(session.piece, with: self)
        // Its way back gone from the screen, by its time or by another notice, a deleted draft leaves the file too.
        following = session.told.$notice.map { $0?.offer == .putDraftBack }.removeDuplicates().dropFirst().filter { !$0 }
            .sink { [weak self] _ in Task { await self?.keepLast() } }
    }

    // MARK: - The list

    /// Reads the drafts, with the bars and tries of each.
    func read() async {
        await sources.refresh()
        await list()
    }

    /// The drafts as `sources` has them, but the one deleted.
    private func list() async {
        let core = PieceCore(piece: sources.piece)
        var listed: [Listed] = []
        for draft in sources.layers.drafts.reversed() where draft.id != leaving?.draft.id {
            let lanes = await core.draftLanes(draft.id).value
            listed.append(Listed(draft: draft, bars: lanes.map { PolkaDraftPlace.bars(of: $0.written) }, tries: lanes?.tries.count ?? 0))
        }
        // One that went while they were read is not among them.
        self.listed = listed.filter { $0.id != leaving?.draft.id && sources.layers.draft($0.id) != nil }
    }

    /// The draft renamed, on its sheet too.
    func rename(_ draft: SourceLayers.Draft, to name: String) async {
        tries.keepRemoved()
        await sources.renameDraft(draft, to: name)
        refused = sources.status
        if let now = sources.layers.draft(draft.id)?.name, open?.id == draft.id { open?.name = now }
        await list()
    }

    /// The draft deleted, with a way back on the piece's line; its sheet goes first, and what is written comes back where a try of it stood.
    func remove(_ draft: SourceLayers.Draft) {
        guard let session, session.piece.triesChange() else { return }
        if open?.id == draft.id { close() }
        Task {
            while leaving != nil { await keepLast() }
            leaving = (draft, [])
            listed?.removeAll { $0.id == draft.id }
            let stood = await standing.leave(draft.id)
            // The piece closed meanwhile, say: the draft has left the file, or is on its way out.
            guard going == nil, leaving?.draft.id == draft.id else { return }
            leaving = (draft, stood)
            session.show(PolkaSessionNotice(text: text.format("polkaDraft.removed", draft.name), detail: stood.isEmpty ? nil : text["polkaTry.written"], offer: .putDraftBack))
        }
    }

    /// «Вернуть» of a deleted draft.
    func putBack() {
        let stood = leaving?.stood ?? []
        leaving = nil
        session?.closeNotice()
        Task {
            if !stood.isEmpty { await standing.putBack(stood) }
            await list()
        }
    }

    // MARK: - The sheet

    /// «Взять в черновик»: the notes of `span` that `part` names go into a new draft named `name` (music-core's own name when empty),
    /// whose sheet opens with a way back; `beside`: a recording of the piece and what of it stands there, its sound where its notes are not known.
    /// False, with why in `refused`, when music-core refused it.
    func take(_ part: String, of span: Range<Double>, named name: String, beside: (original: String, show: String)? = nil) async -> Bool {
        guard session?.piece.triesChange() == true else { return false }
        let choice = DraftChoice(part: part, into: .new, way: DraftChoice.Way(drop: .place))
        guard let id = await sources.createDraft(choice, span: span, from: sources.piece), let made = sources.layers.draft(id) else {
            refused = sources.status
            return false
        }
        await sources.renameDraft(made, to: name)
        let lacks = await put(beside, in: id)
        refused = nil
        guard let draft = sources.layers.draft(id) else { return false }
        show(draft)
        told.show(PolkaSessionNotice(text: text.format("polkaDraft.made", draft.name), detail: lacks, bringsBack: true, backTitle: text["polkaPiece.pencil.undo"]))
        return true
    }

    /// The piece's recordings whose sound is on this iPad.
    func recordings() async -> [SourceLayers.Original] {
        await sources.refresh()
        return sources.layers.originals.filter { $0.isRecording && $0.isHere }
    }

    /// The recording beside a draft just made; why only its sound is there, in words, when its notes were asked for.
    private func put(_ beside: (original: String, show: String)?, in draft: String) async -> String? {
        guard let beside else { return nil }
        func change(_ show: String) async -> Bool {
            await sources.change(.draftsBeside, ["draft": draft, "original": beside.original, "show": show, "now": SourcesController.now()]) != nil
        }
        guard await !change(beside.show) else { return nil }
        let why = sources.status
        return await change(DraftEvent.Beside.sound.rawValue) ? why : nil
    }

    /// The draft of a try that stands in the piece, at that try.
    func show(_ standing: PolkaStandingTries.Try) {
        Task {
            if sources.layers.draft(standing.draft) == nil { await sources.refresh() }
            if let draft = sources.layers.draft(standing.draft) { show(draft, at: standing) }
        }
    }

    /// The plate of the try that starts at `onset` in the notes touched: its draft opens, or, by its arrow (`back`), what is written comes back.
    func plateTouched(at onset: Double, back: Bool) {
        guard let one = standing.tries.first(where: { $0.ticks.lowerBound == onset }) else { return }
        if back { standing.takeOut(one) } else { show(one) }
    }

    /// The draft's sheet over the notes, whose sound stops, `at` a try of it; the notes give way to it as to another view of the piece.
    func show(_ draft: SourceLayers.Draft, at one: PolkaStandingTries.Try? = nil) {
        guard let session, open == nil else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        let opened = PolkaDraft(draft, piece: sources.piece, text: text)
        opened.sound.player.tempo.share = session.player.tempo.share
        let notes = PolkaNotesStand(session.score)
        let run = PolkaViewCrossing.shared.begin(in: session.score.webView.window, patience: PolkaViewCrossing.pagesPatience) { await notes.chosen() }
        opened.sheet.stands = { [weak opened] in
            PolkaViewCrossing.shared.arrive(run) { place in
                guard let opened else { return nil }
                return await PolkaDraftStand(opened).frame(of: place)
            }
        }
        opened.sheet.pressed = { [weak self, weak opened] event in
            switch event {
            case .play(let variant): opened?.play(variant)
            case .pause: opened?.sound.pause()
            case .choose(let variant): opened?.choose(variant)
            case .open: self?.close(at: opened?.from?.inPiece)
            case .paper: opened?.panels.paperTouched()
            case .more(let more): self?.tries.menu = more
            case .put(let variant): self?.tries.putIn(variant)
            case .takeOut(let variant): self?.tries.takeOut(variant)
            case .chord(let chord): self?.offers.chord = chord
            case .beside(let press): opened?.beside.press(press)
            case .stretch(let from, let to): opened?.beside.move(from: from, to: to)
            }
        }
        opened.beside.ways = PolkaDraftBeside.Ways(
            file: { [own = session.piece.own?.id] original in own.flatMap { OriginalSounds.file(project: $0, original: original) } },
            change: { [weak self] in self?.tries.beside($0) { self?.offers.shown } },
            open: { [weak self] in
                self?.close()
                self?.opensRecording?($0)
            },
            hush: { [weak session] in if session?.player.hearingAlone == true { session?.player.stopAlone() } },
            say: { [weak self] in self?.told.show(PolkaSessionNotice(text: $0)) })
        session.coverNotes(.draft)
        (tries.draft, offers.draft) = (opened, opened)
        open = opened
        Task { await opened.read(place: one?.place, choosing: one?.variant) }
    }

    /// Back to the notes as they were left, or, with a `place`, at it, chosen («Открыть в нотах»). The tempo set on the sheet stays the piece's.
    func close(at place: DraftLanesAnswer.Span? = nil) {
        guard let closed = open, let session else { return }
        let score = session.score
        let sheet = PolkaDraftStand(closed)
        let run = PolkaViewCrossing.shared.begin(in: score.webView.window) { await sheet.place(goingTo: score) }
        closed.close()
        tries.end()
        offers.end()
        told.close()
        open = nil
        session.coverNotes(nil)
        session.player.tempo.share = closed.sound.player.tempo.share
        Metronome.shared.attach(session.player)
        Task {
            if let place {
                await PolkaCarriedScore(score: score).still {
                    await score.select(Double(place.onset), Double(place.end), replaces: true)
                    await score.reveal(Double(place.onset))
                }
            }
            PolkaViewCrossing.shared.arrive(run) { await PolkaNotesStand.frame(of: $0, in: score) }
        }
    }

    /// «Отменить» of a draft just made: deleted as any other, so what was tried in it meanwhile has a way back.
    func undoMade() {
        guard let id = open?.id, let draft = sources.layers.draft(id) else { return }
        remove(draft)
    }

    /// The open draft as the list has it, for its name and for deleting it.
    var openDraft: SourceLayers.Draft? { open.flatMap { sources.layers.draft($0.id) } }

    /// The piece's screen goes, and the sheet with it.
    func leave() {
        open?.close()
        tries.end()
        offers.end()
        open = nil
    }
}

extension PolkaDrafts: PieceWorkKeeping {
    /// A deleted draft leaves the file, and nothing brings it back any more.
    func keepLast() async {
        if going == nil, let gone = leaving?.draft {
            going = Task {
                session?.told.close(offering: .putDraftBack)
                await sources.change(.draftsRemove, ["draft": gone.id])
                refused = sources.status
                await standing.read()
                (leaving, going) = (nil, nil)
            }
        }
        await going?.value
    }
}
