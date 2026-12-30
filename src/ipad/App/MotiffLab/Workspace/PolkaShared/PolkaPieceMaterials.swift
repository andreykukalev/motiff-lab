import Combine
import SwiftUI

/// The reading of the notes of a piece that is only a PDF, as its sources show it; what reads is the library's (PdfNotesReading).
@MainActor
protocol PolkaNotesReading: ObservableObject where ObjectWillChangePublisher == ObservableObjectPublisher {
    var stage: PolkaNotesStage { get }
    /// No notes come, and the PDF is as it was.
    func stop()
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
/// sources (PolkaSourceList) show and change it. Notes of a source that are not the main ones open with «Сделать основными» (1.31).
@MainActor
final class PolkaPieceMaterials: ObservableObject {
    /// What of the piece can be on its screen: its main notes, its PDF's pages or one of its recordings, by its id
    /// among the originals.
    enum Source: Equatable {
        case notes, pdf
        case recording(String)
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
        case reading(page: Int, count: Int)
        /// They cannot open or be read in this version, or there is nowhere to keep them (`why`).
        case others, away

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
    /// The reading of the notes of a piece that is only a PDF; nil for any other piece, and where they could not be kept.
    private let reading: (any PolkaNotesReading)?
    /// The piece is only a PDF, and that is not on this iPad: its screen shows nothing else of the piece.
    private let absent: Bool
    /// The piece's sources in the list's order.
    @Published private(set) var sources: [PolkaPieceSource]
    @Published private(set) var on: Source
    /// Awaited before the PDF comes on the screen, for its pages to open where the notes are (PolkaPdfBeside).
    var opensPdf: () async -> Void = {}
    /// Awaited before the notes come back from the PDF, for them to be where its pages were turned to (PolkaPdfBeside).
    var leavesPdf: () async -> Void = {}
    /// The piece that was only a PDF opened again on the notes just read.
    var opensRead: () -> Void = {}
    /// How many places of the main notes wait to be checked.
    var doubtful: () -> Int = { 0 }
    /// The PDF is on its way over the notes, or they back from it.
    private var switching = false
    private var following: AnyCancellable?

    /// The recording on the screen, its id among the originals; nil while it shows none.
    var shown: String? {
        if case .recording(let id) = on { id } else { nil }
    }

    /// `on`: what the piece opens on; a piece without notes on its one source.
    init(piece: OpenPiece, on: Source = .notes, reading: (any PolkaNotesReading)? = nil) {
        self.piece = piece
        self.reading = reading
        absent = false
        pages = piece.own.flatMap { $0.hasNotes && $0.document ? PageMap(starts: $0.documentPages) : nil }
        sources = Self.sources(of: piece, SourceLayers(expected: piece.own))
        if let recording = piece.recording {
            self.on = .recording(recording)
        } else if piece.isDocument {
            self.on = .pdf
        } else {
            self.on = on == .pdf && pages == nil ? .notes : on
        }
        following = reading?.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
    }

    private static func sources(of piece: OpenPiece, _ layers: SourceLayers) -> [PolkaPieceSource] {
        PolkaPieceSource.all(layers, document: piece.isDocument || (piece.own.map { $0.hasNotes && $0.document } ?? false),
                             notes: !piece.isDocument && piece.recording == nil)
    }

    /// Those of a piece that is only a PDF which is not on this iPad.
    init(absent summary: PieceSummary, title: String) {
        piece = OpenPiece(id: 0, title: title, pages: [], timemap: "", isDocument: true, own: summary)
        (reading, pages, absent, on) = (nil, nil, true, .pdf)
        sources = Self.sources(of: piece, SourceLayers(expected: summary)).filter { $0.kind != .recording }
    }

    /// The piece's sources read from music-core, once its screen has landed.
    func read() async {
        let request = OriginalSounds.request(project: piece.own?.id)
        guard let layers = await PieceCore(piece: piece.id).sourceLayers(request).value.map(SourceLayers.init) else { return }
        take(layers)
    }

    /// The layers as read.
    func take(_ layers: SourceLayers) {
        sources = Self.sources(of: piece, layers)
    }

    // MARK: - The open source and its notes

    /// The source on the screen, itself or its notes.
    var open: PolkaPieceSource? {
        switch on {
        case .notes: sources.first(where: \.main)
        case .pdf: sources.first { $0.kind == .pdf || $0.kind == .photos }
        case .recording(let id): sources.first { $0.id == id }
        }
    }

    /// The pair stands in the top bar, but for a piece that is only the notes of a file: there is nothing to choose.
    var paired: Bool {
        open.map { $0.kind != .notes || sources.count > 1 } ?? false
    }

    func notes(of source: PolkaPieceSource) -> Notes {
        if source.main { return .main }
        if source.others { return .others }
        guard piece.isDocument, source.kind != .recording, let reading else { return .away }
        switch reading.stage {
        case .ready: return .ready
        case .reading(let page, let count, _): return .reading(page: page, count: count)
        case .refused: return .refused
        case .queued: return .queued
        case .none: return .none
        }
    }

    /// Stops the reading of the notes; nil once there is nothing left to stop.
    var stopReading: (() -> Void)? {
        guard let reading else { return nil }
        switch reading.stage {
        case .queued, .reading(_, _, true): return { reading.stop() }
        case .none, .refused, .reading, .ready: return nil
        }
    }

    /// Why the notes of `source` neither open nor can be read now; nil where they do.
    func why(_ source: PolkaPieceSource) -> String? {
        switch notes(of: source) {
        case .others: text["polkaPiece.source.others.why"]
        case .away where source.kind == .recording: text["polkaPiece.source.recording.why"]
        case .away where absent: text["polkaPiece.source.absent.why"]
        case .away: text[piece.isDocument ? "polkaPiece.source.unkept.why" : "polkaPiece.source.pdf.why"]
        case .main, .ready, .none, .refused, .queued, .reading: nil
        }
    }

    // MARK: - What is on the screen

    /// Another source chosen in the list: on the side open now where it has it, the main notes, else itself.
    func choose(_ source: PolkaPieceSource) {
        guard source.id != open?.id else { return }
        switch source.kind {
        case .notes: showNotes()
        case .pdf, .photos: showPdf()
        case .recording: show(recording: source.id)
        }
    }

    /// The open source itself, from its notes.
    func showOriginal() {
        guard on == .notes, let open else { return }
        switch open.kind {
        case .notes: break
        case .pdf, .photos: showPdf()
        case .recording: show(recording: open.id)
        }
    }

    /// A recording: its screen opens over the piece's (the speed mark runs until its Play can
    /// answer, `PolkaRecordingSession.appeared`). Changes `on`.
    func show(recording id: String) {
        guard shown != id, sources.contains(where: { $0.id == id && $0.kind == .recording }) else { return }
        PolkaSpeed.beginOpening(PolkaSpeed.viewSwitch)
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
            await opensPdf()
            switching = false
            // A recording chosen on the way stays.
            if on == from { on = .pdf }
        }
    }

    /// «Ноты»: the main notes are where they were, after the PDF where its pages
    /// were turned to, or those just read open with the piece; asked again on the way, nothing more. Changes `on`.
    func showNotes() {
        guard on != .notes, !switching else { return }
        if piece.isDocument {
            if reading?.stage == .ready { opensRead() }
            return
        }
        guard on == .pdf else {
            PolkaSpeed.untilDrawn(PolkaSpeed.viewSwitch)
            return uncover(.notes, probe: "score")
        }
        let mark = PolkaSpeed.begin(PolkaSpeed.viewSwitch)
        switching = true
        Task {
            await leavesPdf()
            switching = false
            uncover(.notes, probe: "score")
            DispatchQueue.main.async { PolkaSpeed.end(PolkaSpeed.viewSwitch, mark) }
        }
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
        on == .notes ? text["polkaPiece.materials.notes"] : open.map(title(of:)) ?? ""
    }

    /// Its name in the list (B-75): the file's or the musician's, else what it is; notes alone by how they came, for
    /// those read or heard are never shown as a file's.
    func name(of source: PolkaPieceSource) -> String {
        if source.kind == .notes {
            switch source.from {
            case "import": return text["polkaPiece.materials.notes.file"]
            case "pdfRecognition": return text["polkaPiece.materials.notes.scan"]
            case "audioRecognition": return text["polkaPiece.materials.notes.recording"]
            default: return text["polkaPiece.materials.notes"]
            }
        }
        return source.name.isEmpty ? title(of: source) : source.name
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
        case .none, .away: return text["polkaPiece.source.state.none"]
        case .refused: return text["polkaPiece.source.state.refused"]
        case .queued: return text["polkaPiece.source.state.queued"]
        case .reading(let page, let count): return text.format("polkaPiece.source.state.reading", String(page), String(count))
        }
    }
}
