import Foundation

/// «Распознать» of a recording (brief 4.12; canvas ZV-38, B-119, B-153, B-154): what the musician knows of it, a stretch of it read by the
/// scan server and its bars shown in place of the wave, one of them going round in the recording, a chord they put right, and the way of the
/// notes into the piece. Nothing is sent before the button that says what is. The screen owns it and opens its panel and its windows; the
/// whole recording's notes are kept by the library (`PolkaMaterialsKeeping`), for the piece may open again with them.
@MainActor
final class PolkaRecordingRecognition: ObservableObject {
    struct Shown {
        var read: RecordingRead
        let answer: RecordingBarsAnswer
        /// The bar that goes round; nil: none was chosen.
        var bar: RecordingBarsAnswer.Bar?
    }

    /// A window over the screen.
    enum Window {
        case whole, chord
    }

    @Published var entry = FrameEntry()
    @Published var key: RecordingFrameAnswer.Key?
    /// The metres, the keys and the piece's notes music-core offers; nil until read.
    @Published private(set) var offer: RecordingFrameAnswer?
    @Published private(set) var shown: Shown?
    /// Why the stretch was not read, for the panel.
    @Published private(set) var problem: String?
    /// The panel asks about the segment; false: it offers the two ways (in a narrow window).
    @Published var asksStretch = false
    @Published var window: Window?
    /// The panel is on the screen, so what comes of the reading shows at once.
    var panelOpen = false
    let reading: RecordingReading
    private let store: RecordingReads
    private var reads: [RecordingRead] = []
    private weak var session: PolkaRecordingSession?
    private weak var materials: PolkaPieceMaterials?
    /// «Цикл» as the musician had it before a bar went round.
    private var cycle: Bool?

    init(reading: RecordingReading? = nil, store: RecordingReads = .standard) {
        self.reading = reading ?? .shared
        self.store = store
    }

    /// The screen's recording, once.
    func take(_ session: PolkaRecordingSession, _ materials: PolkaPieceMaterials) {
        guard self.session == nil else { return }
        (self.session, self.materials) = (session, materials)
        if let asked { reads = store.reads(of: asked.original, in: asked.project) }
    }

    /// The recording to ask for, all of it; nil for a piece that is in no library.
    private var asked: RecordingReading.Asked? {
        guard let session, let project = session.piece.own?.id, let original = session.original else { return nil }
        return .init(project: project, original: original)
    }

    /// What music-core offers, as the panel or the window opens.
    func look() async {
        guard offer == nil, let session else { return }
        offer = await PieceCore(piece: session.piece.id).frame(language: session.text.language).value
    }

    // MARK: - A stretch

    /// The segment as it was read before; nil where it was not.
    var kept: RecordingRead? {
        session?.wholeSegment.flatMap { segment in reads.first { $0.stretch == segment } }
    }

    /// The segment's sound goes to the scan server. What comes shows while the panel is open, else it is told.
    func send(_ account: Account) {
        guard var asked, let session, let stretch = session.wholeSegment else { return }
        asked.stretch = stretch
        problem = nil
        let (entered, key) = (FrameEntry(signature: entry.signature).fields, key)
        Task {
            await reading.read(asked, account: account, text: session.text) { heard in
                switch heard {
                case .failure(let why): fails(why.message)
                case .success(let heard): await took(RecordingRead(stretch, heard: heard.request, entered: entered, key: key))
                }
            }
        }
    }

    private func took(_ read: RecordingRead) async {
        guard let session else { return }
        let unkept = !keep(read)
        guard panelOpen else {
            let text = session.text
            return session.show(PolkaSessionNotice(text: text.format("polkaRecording.read.stretch.ready", session.span(from: read.start, to: read.end)),
                                                   detail: text[unkept ? "polkaRecording.read.unkept" : "polkaRecording.read.stretch.ready.more"]))
        }
        await open(read)
        if unkept { session.show(PolkaSessionNotice(text: session.text["polkaRecording.read.unkept"])) }
    }

    /// In the panel while it is open, else on the map's line.
    private func fails(_ why: String) {
        if panelOpen { return problem = why }
        guard let session else { return }
        session.show(PolkaSessionNotice(text: session.text["polkaRecording.read.failed"], detail: why))
    }

    /// On this iPad, and at hand while the screen is open even where the disk refuses it: false then.
    private func keep(_ read: RecordingRead) -> Bool {
        reads = reads.filter { $0.stretch != read.stretch } + [read]
        guard let asked else { return false }
        return (try? store.keep(read, of: asked.original, in: asked.project)) != nil
    }

    /// The bars of `read` in place of the wave, its stretch the segment.
    func open(_ read: RecordingRead) async {
        guard let session, let answer = await PieceCore.recordingBars(read.request(language: session.text.language)), !answer.bars.isEmpty else {
            return fails(session?.text["polkaRecording.read.stretch.nothing"] ?? "")
        }
        problem = nil
        // The recording was left meanwhile, and its result waits for the next time.
        guard materials?.shown == session.original || session.piece.recording != nil else { return }
        session.player.hold(segment: RecordingSegment(start: read.start, end: read.end))
        shown = Shown(read: read, answer: answer)
        materials?.readings.closesStretch = { [weak self] in self?.close() }
    }

    // MARK: - The bars

    /// The bar goes round in the recording from its start; the one that does, chosen again, gives the whole stretch back.
    func choose(_ bar: RecordingBarsAnswer.Bar) {
        guard let session, shown != nil else { return }
        if shown?.bar == bar { return wholeAgain() }
        shown?.bar = bar
        if cycle == nil { cycle = session.player.cycle }
        session.player.hold(segment: RecordingSegment(start: bar.stretch.lowerBound, end: bar.stretch.upperBound))
        session.player.turnCycle(true)
        session.place(at: bar.startMs)
        if session.player.state == .stopped { session.play() }
    }

    /// No bar is chosen: the segment is the stretch again, and «Цикл» as it was, unless the musician turned it off meanwhile.
    private func wholeAgain() {
        guard let session, let read = shown?.read else { return }
        shown?.bar = nil
        if let cycle, session.player.cycle { session.player.turnCycle(cycle) }
        cycle = nil
        session.player.hold(segment: RecordingSegment(start: read.start, end: read.end))
    }

    /// The segment is another one than these bars', chosen among the bookmarks or taken off: the wave shows it.
    func segmentChanged(to segment: Range<Int>?) {
        guard let shown, segment != (shown.bar?.stretch ?? shown.read.stretch) else { return }
        leave()
    }

    /// Back to the wave, the segment as it was read.
    func close() {
        wholeAgain()
        leave()
    }

    /// The bars are off the screen.
    func leave() {
        if let cycle, let session, session.player.cycle { session.player.turnCycle(cycle) }
        cycle = nil
        shown = nil
        if window == .chord { window = nil }
        materials?.readings.closesStretch = nil
    }

    /// The chord of `bar` as the musician put it right, else as it was read; nil where the app is not sure.
    func chord(of bar: RecordingBarsAnswer.Bar) -> (name: String, own: Bool)? {
        if let own = shown?.read.chords[bar.startMs] { return (own, true) }
        return bar.chord.map { ($0, false) }
    }

    /// The chosen bar's chord by the musician; empty, what was read is back.
    func correct(_ chord: String) {
        window = nil
        guard let bar = shown?.bar, var read = shown?.read, let session else { return }
        read.chords[bar.startMs] = chord.isEmpty ? nil : chord
        shown?.read = read
        if !keep(read) { session.show(PolkaSessionNotice(text: session.text["polkaRecording.read.unkept"])) }
    }

    // MARK: - Notes in the piece

    /// «Открыть как ноты»: the stretch's notes are kept in the piece the first time, and show.
    func openAsNotes(_ keeper: any PolkaMaterialsKeeping) async {
        guard let materials, var read = shown?.read, let asked else { return }
        if read.notes == nil || !has(read.notes) {
            guard let id = await keeper.keep(heard: read.fields, of: asked.original, in: materials) else { return }
            read.notes = id
            _ = keep(read)
            if shown?.read.stretch == read.stretch { shown?.read.notes = id }
        }
        // A piece that had no notes has opened again on these.
        guard !materials.piece.isDocument, let source = materials.sources.first(where: { $0.id == asked.original }) else { return }
        materials.showNotes(of: source)
    }

    /// The recording's notes in the piece are those of `id`.
    private func has(_ id: String?) -> Bool {
        guard let id, let materials, let asked, let source = materials.sources.first(where: { $0.id == asked.original }) else { return false }
        return source.main ? materials.layers.working == id : source.others?.id == id
    }

    /// The whole recording, once the window's button said what is sent.
    func sendWhole(_ choice: FrameChoice, _ account: Account, _ keeper: any PolkaMaterialsKeeping) {
        window = nil
        guard let asked, let materials else { return }
        keeper.recognise(asked.original, choice, account, in: materials)
    }
}
