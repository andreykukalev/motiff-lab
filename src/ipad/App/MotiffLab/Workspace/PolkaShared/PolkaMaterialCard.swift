import Foundation

/// One card of «Материалы пьесы» (canvas B-76, B-124): an original of the piece with the notes made from it, or notes that stand alone,
/// of a MusicXML or MIDI file or of an original that is gone.
struct PolkaMaterialCard: Identifiable, Equatable {
    /// Its PDF, photos or recording; nil for notes that stand alone.
    let original: SourceLayers.Original?
    let notes: [SourceLayers.Notes]

    var id: String { original?.id ?? notes.first?.id ?? "" }

    /// The cards of `layers`, the main notes' first, as music-core groups them. A removed original has none, and notes of an old
    /// comparison, which can neither be opened nor made the main ones, are left out.
    static func all(_ layers: SourceLayers) -> [PolkaMaterialCard] {
        var cards = layers.groups.flatMap { group -> [PolkaMaterialCard] in
            let notes = group.notes.filter(\.isListed)
            let original = group.original
            guard original.isRemoved || !(original.isPages || original.isRecording) else { return [PolkaMaterialCard(original: original, notes: notes)] }
            return notes.map { PolkaMaterialCard(original: nil, notes: [$0]) }
        }
        cards += layers.looseNotes.filter(\.isListed).map { PolkaMaterialCard(original: nil, notes: [$0]) }
        return cards.filter { $0.notes.contains(where: \.isWorking) } + cards.filter { !$0.notes.contains(where: \.isWorking) }
    }
}

private extension SourceLayers.Notes {
    /// It has a row: the main notes, and others that can become them.
    var isListed: Bool { isWorking || canMakeWorking }
}

/// The words of the panel's rows.
extension PolkaPieceMaterials {
    /// «5 страниц · на этом iPad», «3:02 · файла нет на этом iPad», and that it is not in the list of sources.
    func line(of original: SourceLayers.Original) -> String {
        var parts: [String] = []
        if let pages = original.pages { parts.append(text.count(original.kind == "images" ? "polkaPiece.source.shots" : "polkaPiece.source.pages", pages)) }
        if let length = original.durationMs { parts.append(SourceLayers.duration(length)) }
        parts.append(text["polkaMaterials.place." + (original.isHere ? original.kept == "link" ? "link" : "here" : "away")])
        if original.hidden { parts.append(text["polkaMaterials.hidden"]) }
        return parts.joined(separator: " · ")
    }

    /// The musician's name for the notes, else the file's they came in, else how they came.
    func name(of notes: SourceLayers.Notes) -> String { name(notes.name, of: notes.op, from: notes.original) }

    func name(of notes: SourceLayers.RemovedNotes) -> String { name(notes.name, of: notes.op, from: notes.original) }

    private func name(_ given: String?, of op: String, from original: String?) -> String {
        if let given, !given.isEmpty { return given }
        if op == "import", let file = layers.original(original), !file.isPages { return file.shown }
        return name(ofNotesFrom: op)
    }

    /// The main notes go only from a piece whose PDF is here to stay.
    func mayRemove(_ notes: SourceLayers.Notes) -> Bool {
        notes.isWorking ? !piece.isDocument && piece.own?.document == true : notes.canMakeWorking
    }

    /// The piece's pages are photos, not a PDF.
    var onPhotos: Bool { layers.original(OriginalEntry.documentId)?.kind == "images" }

    /// Whether they are on the screen, what of them waits to be checked, and where their original is, if it is not here.
    func line(of notes: SourceLayers.Notes) -> String? {
        var parts: [String] = []
        if isOpen(notes) { parts.append(text["polkaMaterials.open"]) }
        let doubtful = notes.isWorking ? doubtful() : 0
        if doubtful > 0 { parts.append(text.count("polkaMaterials.doubtful", doubtful)) }
        if notes.op != "import", let state = notes.state, state != "here" { parts.append(text[state == "removed" ? "polkaMaterials.original.removed" : "polkaMaterials.original.away"]) }
        if notes.hidden { parts.append(text["polkaMaterials.hidden"]) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: - What a row opens

    /// The source that shows `original` itself; nil for one hidden from the list of sources, or one this version shows nowhere.
    func source(of original: SourceLayers.Original) -> PolkaPieceSource? {
        sources.first { $0.id == original.id }
    }

    /// The source whose notes `notes` are.
    func source(of notes: SourceLayers.Notes) -> PolkaPieceSource? {
        sources.first { notes.isWorking ? $0.main : $0.others?.id == notes.id }
    }

    /// `notes` are on the screen.
    func isOpen(_ notes: SourceLayers.Notes) -> Bool {
        switch on {
        case .notes: notes.isWorking
        case .others: open?.others?.id == notes.id
        case .pdf, .recording: false
        }
    }

    func isOpen(_ original: SourceLayers.Original) -> Bool { !on.isNotes && open?.id == original.id }
}
