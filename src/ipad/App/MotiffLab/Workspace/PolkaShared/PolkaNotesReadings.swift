import Combine
import Foundation

/// The notes being read of the open piece's sources, for its pair and its list (PolkaPieceMaterials has it): of its PDF, on this iPad
/// (`pdf`), and of its recordings, by the scan server (`recordings`); and whether the bars read of a stretch are on the screen.
@MainActor
final class PolkaNotesReadings: ObservableObject {
    /// Nil for any piece but one that is only a PDF, and where the notes could not be kept.
    private let pdf: (any PolkaNotesReading)?
    private let recordings: RecordingReading
    private let project: String?
    /// The bars read of a stretch show in place of the recording's wave (canvas B-154), and this closes them; nil: they do not.
    @Published var closesStretch: (() -> Void)?
    /// A recording of this piece is read, or its reading was stopped: it may have notes now.
    let ended = PassthroughSubject<Void, Never>()
    private var following: Set<AnyCancellable> = []

    init(pdf: (any PolkaNotesReading)? = nil, recordings: RecordingReading? = nil, project: String?) {
        (self.pdf, self.recordings, self.project) = (pdf, recordings ?? .shared, project)
        pdf?.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &following)
        self.recordings.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &following)
        self.recordings.$asked.map { $0 != nil && $0?.project == project }.removeDuplicates().dropFirst().filter { !$0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.ended.send() }.store(in: &following)
    }

    /// How far the notes are of a source that has none yet.
    func notes(of source: PolkaPieceSource) -> PolkaPieceMaterials.Notes {
        if source.kind == .recording {
            if let at = recordings.progress(project: project, original: source.id) { return .reading(page: at.done, count: at.count) }
            return source.here ? .none : .away
        }
        guard let pdf else { return .away }
        switch pdf.stage {
        case .ready: return .ready
        case .reading(let page, let count, _): return .reading(page: page, count: count)
        case .refused: return .refused
        case .queued: return .queued
        case .none: return .none
        }
    }

    /// The PDF's notes are read, and the piece opens again with them.
    var pdfIsRead: Bool { pdf?.stage == .ready }

    /// The pages of `source` are with the scan server.
    func isSent(_ source: PolkaPieceSource) -> Bool { source.kind != .recording && pdf?.isSent == true }

    /// Why the pages of `source` sent last came to nothing; nil where they did not.
    func trouble(_ source: PolkaPieceSource, _ text: UIText) -> String? {
        source.kind == .recording || source.kind == .notes ? nil : pdf?.trouble(text)
    }

    /// What a recording being read is asked for now.
    func words(_ text: UIText) -> String { recordings.step.words(text) }

    /// Stops the reading of the notes of `source`; nil once there is nothing left to stop.
    func stop(_ source: PolkaPieceSource) -> (() -> Void)? {
        if source.kind == .recording { return recordings.keeping ? nil : { [recordings] in recordings.stop() } }
        guard let pdf else { return nil }
        switch pdf.stage {
        case .queued, .reading(_, _, true): return { pdf.stop() }
        case .none, .refused, .reading, .ready: return nil
        }
    }
}
