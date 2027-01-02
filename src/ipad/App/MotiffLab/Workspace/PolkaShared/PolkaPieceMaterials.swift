import Combine
import SwiftUI

/// The reading of the notes of a piece that is only a PDF, as its sources show it; what reads is the library's (PdfNotesReading).
@MainActor
protocol PolkaNotesReading: ObservableObject where ObjectWillChangePublisher == ObservableObjectPublisher {
    var stage: PolkaNotesStage { get }
    /// Its pages are with the scan server, which the panel follows page by page.
    var isSent: Bool { get }
    /// No notes come, and the PDF is as it was.
    func stop()
    /// Why the pages sent last came to nothing; nil where they did not.
    func trouble(_ text: UIText) -> String?
}

/// The notes of a source that are not the main ones, on the piece's screen; what opens them is the screen's (PolkaOtherNotes).
@MainActor
protocol PolkaOtherNotesOpening: AnyObject {
    /// They open at the bar the main notes show, ready to come on the screen; false where they could not.
    func open(_ source: PolkaPieceSource) async -> Bool
    /// The main notes go to the bar these were taken to.
    func leave() async
    /// They have left the screen, or never came to it.
    func forget()
}

enum PolkaNotesStage: Equatable {
    /// Not begun, or it came to nothing.
    case none
    case refused
    /// Another piece's notes are being read.
    case queued
    /// `stoppable` until the last page is read.
    case reading(page: Int, count: Int, stoppable: Bool)
    case ready
}

/// The sources of the piece on the screen and which of them is open, itself or its notes (brief of 29.12, part 9; canvas B-75, B-10,
/// PS-12): the piece's PDF or photos, its recordings and the main notes, as music-core lists them (`sources.layers`), and how far the
/// notes of a PDF without them are (`reading`). The piece's screen owns it; the pair of the top bar (PolkaSourcePair) and the list of
/// sources (PolkaSourceList) show and change it. Notes of a source that are not the main ones open over the main ones (`otherNotes`).
@MainActor
final class PolkaPieceMaterials: ObservableObject {
    /// What of the piece can be on its screen: its main notes, its PDF's pages, one of its recordings, by its id
    /// among the originals, or the notes of a source that are not the main ones, by the source's id.
    enum Source: Equatable {
        case notes, pdf
        case recording(String)
        case others(String)

        /// Notes, the main ones or not: the pair's second side.
        var isNotes: Bool {
            switch self {
            case .notes, .others: true
            case .pdf, .recording: false
            }
        }
    }

    /// The notes of a source, for its second button and its line in the list.
    enum Notes: Equatable {
        /// The piece's main notes; `ready`: read a moment ago, and the piece opens again with them.
        case main, ready
        /// None yet: «Распознать».
        case none
        /// The iPad cannot read them in this file; the panel says why.
        case refused
        /// Asked for: behind another piece's, or being read.
        case queued
        /// The page of a PDF, or how many parts of a recording are heard, of how many.
        case reading(page: Int, count: Int)
        /// Notes that are not the main ones: they open to be looked at.
        case others
        /// They cannot be read in this version, there is nowhere to keep them, or a recording's sound is not on this iPad (`why`).
        case away

        /// Asked for and not there yet.
        var isComing: Bool {
            switch self {
            case .queued, .reading: true
            case .main, .ready, .none, .refused, .others, .away: false
            }
        }
    }

    let piece: OpenPiece
    /// Which bars the pages of the PDF kept in the piece have, roughly; nil for a piece with no PDF beside its notes.
    let pages: PageMap?
    let text = UIText.current
    /// The notes being read of its PDF and its recordings, and the bars read of a stretch.
    let readings: PolkaNotesReadings
    /// The piece is only a PDF, and that is not on this iPad: its screen shows nothing else of the piece.
    private let absent: Bool
    /// What music-core lists of the piece, as read last; until then, what its own summary says.
    @Published private(set) var layers: SourceLayers
    @Published private(set) var on: Source
    /// The notes that are opening, for the pair to show their side at the touch.
    @Published private(set) var coming: Source?
    /// Awaited before the PDF comes on the screen, for its pages to open where the notes are (PolkaPdfBeside).
    var opensPdf: () async -> Void = {}
    /// Awaited before the notes come back from the PDF, for them to be where its pages were turned to (PolkaPdfBeside).
    var leavesPdf: () async -> Void = {}
    /// What opens the notes that are not the main ones.
    weak var otherNotes: (any PolkaOtherNotesOpening)?
    /// The piece that was only a PDF opened again on the notes just read.
    var opensRead: () -> Void = {}
    /// How many places of the main notes wait to be checked.
    var doubtful: () -> Int = { 0 }
    /// The PDF is on its way over the notes, or they back from it.
    private var switching = false
    private var following: Set<AnyCancellable> = []

    /// The recording on the screen, its id among the originals; nil while it shows none.
    var shown: String? {
        if case .recording(let id) = on { id } else { nil }
    }

    /// `on`: what the piece opens on; a piece without notes on its one source.
    init(piece: OpenPiece, on: Source = .notes, reading: (any PolkaNotesReading)? = nil, hearing: RecordingReading? = nil) {
        self.piece = piece
        readings = PolkaNotesReadings(pdf: reading, recordings: hearing, project: piece.own?.id)
        absent = false
        pages = piece.own.flatMap { $0.hasNotes && $0.document ? PageMap(starts: $0.documentPages) : nil }
        layers = SourceLayers(expected: piece.own)
        if let recording = piece.recording {
            self.on = .recording(recording)
        } else if piece.isDocument {
            self.on = .pdf
        } else {
            self.on = on == .pdf && pages == nil ? .notes : on
        }
        readings.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &following)
        readings.ended.sink { [weak self] in Task { await self?.read() } }.store(in: &following)
    }

    /// The piece's sources in the list's order, worked out from `layers`; of a piece whose PDF is not on this iPad only that.
    var sources: [PolkaPieceSource] {
        let all = PolkaPieceSource.all(layers, document: piece.isDocument || (piece.own.map { $0.hasNotes && $0.document } ?? false),
                                       notes: !piece.isDocument && piece.recording == nil)
        return absent ? all.filter { $0.kind != .recording } : all
    }

    /// Those of a piece that is only a PDF which is not on this iPad.
    init(absent summary: PieceSummary, title: String) {
        piece = OpenPiece(id: 0, title: title, pages: [], timemap: "", isDocument: true, own: summary)
        readings = PolkaNotesReadings(project: summary.id)
        (pages, absent, on) = (nil, true, .pdf)
        layers = SourceLayers(expected: summary)
    }

    /// The piece's sources read from music-core, once its screen has landed.
    func read() async {
        let request = OriginalSounds.request(project: piece.own?.id)
        guard let layers = await PieceCore(piece: piece.id).sourceLayers(request).value.map(SourceLayers.init) else { return }
        take(layers)
    }

    /// The layers as read. What was on the screen and is a source no longer, removed or put away from the list, gives way to the
    /// piece's PDF or its main notes: changes `on`.
    func take(_ layers: SourceLayers) {
        self.layers = layers
        guard open == nil, piece.recording == nil, on != .notes else { return }
        if piece.isDocument { showPdf() } else { showNotes() }
    }

    // MARK: - The open source and its notes

    /// The source on the screen, itself or its notes.
    var open: PolkaPieceSource? {
        switch on {
        case .notes: sources.first(where: \.main)
        case .pdf: sources.first { $0.kind == .pdf || $0.kind == .photos }
        case .recording(let id), .others(let id): sources.first { $0.id == id }
        }
    }

    /// The side of the pair that is chosen: the notes', from the touch on it.
    var onNotes: Bool { (coming ?? on).isNotes || readings.closesStretch != nil }

    /// The pair stands in the top bar, but for a piece that is only the notes of a file: there is nothing to choose.
    var paired: Bool {
        open.map { $0.kind != .notes || sources.count > 1 } ?? false
    }

    func notes(of source: PolkaPieceSource) -> Notes {
        if source.main { return .main }
        if source.others != nil { return .others }
        return source.kind == .recording || piece.isDocument ? readings.notes(of: source) : .away
    }

    /// Why the notes of `source` neither open nor can be read now; nil where they do.
    func why(_ source: PolkaPieceSource) -> String? {
        switch notes(of: source) {
        case .away where source.kind == .recording: text["polkaRecording.missing.short"]
        case .away where absent: text["polkaPiece.source.absent.why"]
        case .away: text[piece.isDocument ? "polkaPiece.source.unkept.why" : "polkaPiece.source.pdf.why"]
        case .main, .ready, .none, .refused, .queued, .reading, .others: nil
        }
    }

    // MARK: - What is on the screen

    /// Another source chosen in the list: on the side open now where it has it, its notes from notes, else itself.
    func choose(_ source: PolkaPieceSource) {
        guard source.id != open?.id else { return }
        if on.isNotes || source.kind == .notes, source.main || source.others != nil {
            showNotes(of: source)
        } else {
            show(source)
        }
    }

    /// The open source itself, from its notes or from the bars read of a stretch.
    func showOriginal() {
        if let closesStretch = readings.closesStretch { return closesStretch() }
        guard on.isNotes, let open else { return }
        show(open)
    }

    /// The notes of `source`: the main ones, or its own, or those just read.
    func showNotes(of source: PolkaPieceSource) {
        if !source.main, source.others != nil { showOthers(source) } else { showNotes() }
    }

    /// `source` itself.
    func show(_ source: PolkaPieceSource) {
        switch source.kind {
        case .notes: break
        case .pdf, .photos: showPdf()
        case .recording: show(recording: source.id)
        }
    }

    /// The notes of `source` that are not the main ones, at the bar on the screen; asked again on the way, nothing more. What was on
    /// the screen stays while they open, and where they could not. Changes `on`.
    private func showOthers(_ source: PolkaPieceSource) {
        guard on != .others(source.id), !switching, let otherNotes else { return }
        let mark = PolkaSpeed.begin(PolkaSpeed.viewSwitch)
        switching = true
        let from = on
        coming = .others(source.id)
        Task {
            switch from {
            case .pdf: await leavesPdf()
            case .others: await otherNotes.leave()
            case .notes, .recording: break
            }
            let opened = await otherNotes.open(source)
            (switching, coming) = (false, nil)
            // A recording chosen on the way stays.
            if on != from { otherNotes.forget() } else if opened { uncover(.others(source.id), probe: "others") }
            DispatchQueue.main.async { PolkaSpeed.end(PolkaSpeed.viewSwitch, mark) }
        }
    }

    /// A recording: its screen opens over the piece's (the speed mark runs until its Play can
    /// answer, `PolkaRecordingSession.appeared`). Changes `on`.
    func show(recording id: String) {
        guard shown != id, sources.contains(where: { $0.id == id && $0.kind == .recording }) else { return }
        PolkaSpeed.beginOpening(PolkaSpeed.viewSwitch)
        if case .others = on, let otherNotes {
            Task {
                await otherNotes.leave()
                otherNotes.forget()
            }
        }
        on = .recording(id)
    }

    /// «PDF» chosen: its pages come over the notes, where the notes are (`opensPdf`; the speed mark runs until they are
    /// at rest, `PolkaPdfSession`), or are uncovered in a piece that is only a PDF; asked again on the way, nothing more. Changes `on`.
    func showPdf() {
        guard on != .pdf, !switching else { return }
        if piece.isDocument {
            PolkaSpeed.untilDrawn(PolkaSpeed.viewSwitch)
            return uncover(.pdf, probe: "pdf")
        }
        guard pages != nil else { return }
        PolkaSpeed.beginOpening(PolkaSpeed.viewSwitch)
        switching = true
        let from = on
        Task {
            await leavesOthers()
            await opensPdf()
            switching = false
            // A recording chosen on the way stays.
            if on == from { on = .pdf }
            if case .others = from { otherNotes?.forget() }
        }
    }

    /// «Ноты»: the main notes are where they were, after the PDF where its pages
    /// were turned to, after other notes at their bar, or those just read open with the piece; asked again on the way, nothing more. Changes `on`.
    func showNotes() {
        guard on != .notes, !switching else { return }
        if piece.isDocument {
            if readings.pdfIsRead { opensRead() }
            return
        }
        if case .recording = on {
            PolkaSpeed.untilDrawn(PolkaSpeed.viewSwitch)
            return uncover(.notes, probe: "score")
        }
        let mark = PolkaSpeed.begin(PolkaSpeed.viewSwitch)
        switching = true
        Task {
            if on == .pdf { await leavesPdf() } else { await leavesOthers() }
            switching = false
            let others = on != .pdf
            uncover(.notes, probe: "score")
            if others { otherNotes?.forget() }
            DispatchQueue.main.async { PolkaSpeed.end(PolkaSpeed.viewSwitch, mark) }
        }
    }

    /// The pages to read at sight: the main notes or the PDF as they stand, in place of a recording or of other notes. Changes `on`.
    func showPages() {
        if piece.isDocument { showPdf() } else if on != .pdf { showNotes() }
    }

    /// The main notes brought to the bar of the others on the screen, where they are.
    private func leavesOthers() async {
        if case .others = on { await otherNotes?.leave() }
    }

    /// The piece's own screen shows again; the UI tests' probe reads it again: what stood over it named itself as it appeared.
    private func uncover(_ source: Source, probe: String) {
        on = source
        #if DEBUG
        ScreensProbe.latest = probe
        #endif
    }

    // MARK: - Words

    /// The source's name on its button: «PDF», «Фото», «Запись», «Ноты».
    func title(of source: PolkaPieceSource) -> String {
        switch source.kind {
        case .pdf: text["polkaPiece.materials.pdf"]
        case .photos: text["polkaPiece.source.photos"]
        case .recording: text["polkaRecording.badge"]
        case .notes: text["polkaPiece.materials.notes"]
        }
    }

    /// The side on the screen, on the one button of a narrow window.
    var shownTitle: String {
        onNotes ? text["polkaPiece.materials.notes"] : open.map(title(of:)) ?? ""
    }

    /// Its name in the list (B-75): the file's or the musician's, else what it is; notes alone by how they came, for
    /// those read or heard are never shown as a file's.
    func name(of source: PolkaPieceSource) -> String {
        if source.kind == .notes { return name(ofNotesFrom: source.from) }
        return source.name.isEmpty ? title(of: source) : source.name
    }

    /// Notes named by how they came (`from`, as music-core names it): «Ноты из PDF».
    func name(ofNotesFrom from: String?) -> String {
        let how = ["import": ".file", "pdfRecognition": ".scan", "audioRecognition": ".recording"][from ?? ""] ?? ""
        return text["polkaPiece.materials.notes" + how]
    }

    /// How long it is, under its name: «5 страниц», «3:02», and that a recording's sound is not on this iPad.
    func size(of source: PolkaPieceSource) -> String? {
        var parts: [String] = []
        if source.kind == .notes, !source.name.isEmpty { parts.append(source.name) }
        if let pages = source.pages { parts.append(text.count(source.kind == .photos ? "polkaPiece.source.shots" : "polkaPiece.source.pages", pages)) }
        if let length = source.durationMs { parts.append(SourceLayers.duration(length)) }
        if !source.here { parts.append(text["polkaRecording.missing.short"]) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// What of its notes there is: «ноты есть, 6 мест ждут проверки», «ноты распознаются, 1 из 3».
    func state(of source: PolkaPieceSource) -> String {
        switch notes(of: source) {
        case .main:
            let doubtful = doubtful()
            return doubtful > 0 ? text.count("polkaPiece.source.state.doubtful", doubtful) : text["polkaPiece.source.state.there"]
        case .ready, .others: return text["polkaPiece.source.state.there"]
        case .none, .away: return text[readings.trouble(source, text) == nil ? "polkaPiece.source.state.none" : "polkaPdf.scan.failed"]
        case .refused: return text["polkaPiece.source.state.refused"]
        case .queued: return text["polkaPiece.source.state.queued"]
        case .reading(_, 1): return text["polkaPiece.source.state.reading.whole"]
        case .reading(let page, let count): return text.format("polkaPiece.source.state.reading", String(page), String(count))
        }
    }
}
