import Combine
import Foundation

/// The labels of приёмы across the library (brief 4.11.10, 4.11.11, 6.8.2 item 10; decision record 0044): gathered,
/// as the tags are, from what each piece's file keeps (`PieceSummary.labels`) in the library's order; a piece whose
/// labels changed on its screen counts as it stands there (`keep`) until its file is written and read again (`saved`).
/// music-core works the catalogue out each time (`library.labels` and its calls); nothing is stored here but the last
/// answer the screens draw from, read again as the library's pieces change. The app never proposes a label and counts
/// nothing but a label's places.
@MainActor
final class LabelCatalogue: ObservableObject {
    /// The labels, the one on most places first, and the names last used first.
    @Published private(set) var listed = LabelsAnswer()
    /// The pieces whose labels changed on the screen, as they stand there, until their files are read again.
    private(set) var edited: [URL: [PlaceLabelEntry]] = [:]
    let library: LibraryModel
    private var watching: AnyCancellable?

    init(library: LibraryModel) {
        self.library = library
        // The library's pieces are set after this is told: read on the next turn of the main actor.
        watching = library.$entries.sink { [weak self] _ in Task { await self?.refresh() } }
    }

    /// The app's key of a piece in the catalogue: its file's path.
    nonisolated static func key(_ file: URL) -> String { file.path }

    /// The pieces the catalogue is worked out from: the library's lines in their order, each with the labels its file
    /// keeps, or those it has on the screen (`edited`); pieces with no label are left out.
    nonisolated static func pieces(_ files: [URL], summaries: [URL: PieceSummary], edited: [URL: [PlaceLabelEntry]]) -> [LabelledPiece] {
        files.compactMap { file in
            let labels = edited[file] ?? summaries[file]?.labels ?? []
            return labels.isEmpty ? nil : LabelledPiece(project: key(file), labels: labels)
        }
    }

    private var pieces: [LabelledPiece] {
        Self.pieces(library.entries.map(\.url), summaries: library.summaries, edited: edited)
    }

    /// The file of a place's piece; nil when the library no longer lists it.
    func file(of project: String) -> URL? {
        library.entries.first { Self.key($0.url) == project }?.url
    }

    /// The piece on the screen has these labels now; the list is read again. Changes `edited` and `listed`.
    func keep(_ file: URL, labels: [PlaceLabelEntry]) async {
        guard edited[file] != labels else { return }
        edited[file] = labels
        await refresh()
    }

    /// The piece's file was written and the library has read it again: it counts as its file keeps it.
    func saved(_ file: URL) async {
        guard edited.removeValue(forKey: file) != nil else { return }
        await refresh()
    }

    /// The labels and the names last used, read again from the library as it is now.
    func refresh() async {
        if let answer: LabelsAnswer = await ask(.libraryLabels, [:]), answer != listed { listed = answer }
    }

    /// What typing finds: the labels that hold it (ё as е, any case; all, last used first, with nothing typed) and the
    /// name to create.
    func search(_ typed: String) async -> LabelSearchAnswer {
        await ask(.libraryLabelsSearch, ["typed": typed]) ?? LabelSearchAnswer()
    }

    /// The places of `label` in `order`.
    func places(of label: String, order: LabelOrder) async -> [LabelPlaceRef] {
        await listing(label, order)?.places ?? []
    }

    /// The label a name names, as it is spelled (two names are one label when they differ only by letter case or by ё
    /// and е, music-core's rule); nil when no place carries such a label.
    func spelled(_ name: String) async -> String? {
        await listing(name, .pieces)?.name
    }

    /// The files of the pieces that carry `label`, in the library's order.
    func files(with label: String) async -> [URL] {
        var seen: Set<String> = []
        return await places(of: label, order: .pieces).compactMap { seen.insert($0.project).inserted ? file(of: $0.project) : nil }
    }

    private func listing(_ label: String, _ order: LabelOrder) async -> LabelPlacesAnswer? {
        await ask(.libraryLabelsPlaces, ["label": label, "order": order.rawValue])
    }

    /// The place after `place` among those of `label`; nil after the last (no round, no «N из M»).
    func next(of label: String, order: LabelOrder, after place: LabelPlaceRef) async -> LabelNextAnswer.Next? {
        let answer: LabelNextAnswer? = await ask(.libraryLabelsNext, ["label": label, "order": order.rawValue, "from": place.fields])
        return answer?.next
    }

    /// The labelled places of a piece that is not on the screen, with their bars and names, read from its file
    /// (`project.labels`), their addresses said in `language`; nil when the file cannot be read.
    nonisolated static func places(in file: URL, language: String = AppLanguage.current) async -> PieceLabelsAnswer? {
        guard let data = try? Data(contentsOf: file), let text = String(data: data, encoding: .utf8) else { return nil }
        let request = facadeRequest(["file": text, "language": language])
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(.projectLabels, request) }
        return PieceLabelsAnswer.read(answer, of: "project.labels")?.labels
    }

    private func ask<Value: Decodable & Sendable>(_ call: PieceCore.NoPiece, _ fields: [String: Any]) async -> Value? {
        let request = facadeRequest(fields.merging(["pieces": pieces.map(\.fields)]) { $1 })
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(call, request) }
        return FacadeAnswer.decode(Value.self, answer, of: call.rawValue)
    }
}
