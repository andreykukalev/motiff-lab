import Foundation

/// One of a piece's sources (canvas B-75; brief of 29.12, part 9): its PDF, photos of its pages or a recording, with the notes made
/// from it; or notes from a MusicXML or MIDI file, which have no other side (B-124). Worked out from what music-core lists.
struct PolkaPieceSource: Identifiable, Equatable {
    enum Kind: Equatable {
        case pdf, photos, recording
        /// Notes alone, from a file or of no source that is here.
        case notes
    }

    /// The original's id; for the notes alone `notesId`, or their own id where they are not the main ones.
    let id: String
    let kind: Kind
    /// The musician's name for it, else its file's; empty where there is none.
    var name = ""
    var pages: Int?
    var durationMs: Int?
    /// Its bytes are on this iPad.
    var here = true
    /// The piece's main notes are made from it.
    var main = false
    /// The notes it opens where it has no main ones: the last made from it; nil for none.
    var others: SourceLayers.Notes?
    /// How the notes alone came, as music-core names it; nil for another source.
    var from: String?

    static let notesId = "notes"

    /// The sources of `layers`, the PDF first, but notes alone before everything. `document`: the piece keeps the PDF its screen
    /// shows; `notes`: it has notes. A PDF beside notes from a file is the same piece on paper, so those notes are its own; a
    /// recording's are those heard in it. Notes heard in a recording that is not shown are alone: no other source is given them.
    /// Notes that are not the main ones go by the same rules; those no source opens stand alone at the end, so all can be opened
    /// but the ones the musician took out of the list; in a piece with no main notes they open nowhere («Материалы пьесы» makes them
    /// the main ones), and the PDF's side is «Распознать» (IN-18).
    static func all(_ layers: SourceLayers, document: Bool, notes: Bool) -> [PolkaPieceSource] {
        let live = layers.originals.filter { !$0.isRemoved }
        let working = layers.notes.first { $0.id == layers.working }
        let recordings = live.filter { $0.isRecording && !$0.hidden }
        let ofRecording = working.map { $0.isHeard || layers.originals.contains { $0.isRecording && $0.id == working?.original } } ?? false
        let heard = ofRecording ? (working?.original == nil ? recordings.first : recordings.first { $0.id == working?.original }) : nil
        let others = notes ? layers.notes.filter(\.canMakeWorking) : []
        func last(of id: String) -> SourceLayers.Notes? { others.last { $0.original == id } }
        var sources = recordings.map {
            PolkaPieceSource(id: $0.id, kind: .recording, name: $0.shown, durationMs: $0.durationMs, here: $0.isHere,
                             main: notes && $0.id == heard?.id, others: last(of: $0.id))
        }
        let onPaper = document && ofRecording ? others.last { $0.op == "import" } : nil
        if document {
            let pdf = live.first { $0.id == OriginalEntry.documentId }
            sources.insert(PolkaPieceSource(id: OriginalEntry.documentId, kind: pdf?.kind == "images" ? .photos : .pdf, name: pdf?.shown ?? "",
                                            pages: pdf?.pages, main: notes && !ofRecording,
                                            others: last(of: OriginalEntry.documentId) ?? onPaper), at: 0)
        }
        if notes, !sources.contains(where: \.main) {
            let file = live.first { $0.id == OriginalEntry.sourceFileId }
            sources.insert(PolkaPieceSource(id: notesId, kind: .notes, name: ofRecording ? "" : file?.shown ?? "", main: true, from: working?.op), at: 0)
        }
        for index in sources.indices where sources[index].main { sources[index].others = nil }
        return sources + others.filter { other in !other.hidden && !sources.contains { $0.others?.id == other.id } }.map {
            PolkaPieceSource(id: $0.id, kind: .notes, name: $0.name ?? "", others: $0, from: $0.op)
        }
    }
}

extension SourceLayers {
    /// What the piece's own summary says of its sources, until music-core has listed them: the pair stands from the first frame.
    init(expected own: PieceSummary?) {
        self.init()
        guard let own else { return }
        originals = own.originals.map {
            Original(id: $0.id, kind: $0.kind, shown: $0.shown, fileName: $0.fileName, state: "here", removedAt: nil, kept: $0.kept, pages: $0.pages,
                     durationMs: nil, hidden: false, notes: [], pageMarks: 0)
        }
        guard own.hasNotes else { return }
        working = PolkaPieceSource.notesId
        notes = [Notes(id: PolkaPieceSource.notesId, role: "working", name: nil,
                       op: ["scanned": "pdfRecognition", "transcribed": "audioRecognition"][own.origin] ?? "import", engine: nil, at: nil,
                       original: nil, state: nil, edits: 0, taken: 0, hidden: false)]
    }
}
