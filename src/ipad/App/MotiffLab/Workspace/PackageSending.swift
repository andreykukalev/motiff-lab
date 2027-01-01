import Foundation

/// A PDF, photos or a recording of a piece, as a package can take it from this iPad.
struct PackagePart: Equatable, Sendable {
    enum Place: Equatable, Sendable {
        /// In the piece's project file.
        case inFile
        /// A sound kept here beside it.
        case kept(URL)
        /// In the musician's folder, read through this iPad's link to it.
        case linked(OriginalLink)
        /// Not on this iPad.
        case missing
    }

    let original: String
    let isRecording: Bool
    let bytes: Int64
    let sha256: String?
    let place: Place
}

/// A piece of the library as a package can take it: what of it is on this iPad.
struct PackageItem: Identifiable, Equatable, Sendable {
    /// The project's id.
    let id: String
    let file: URL
    let title: String
    let hasNotes: Bool
    let parts: [PackagePart]

    /// Nil for a file no build of today can send: one not read, or a later build's.
    init?(_ file: URL, _ summary: PieceSummary, sounds: URL = OriginalSounds.root, links: URL = OriginalLinks.folder) {
        guard let id = summary.id, !summary.readOnly else { return nil }
        self.id = id
        self.file = file
        title = summary.shownTitle(else: ProjectFiles.title(of: file.lastPathComponent))
        hasNotes = summary.hasNotes
        parts = summary.originals.filter(\.isShown).map { original in
            let place: PackagePart.Place
            if original.inFile {
                place = .inFile
            } else if let sound = OriginalSounds.file(project: id, original: original.id, in: sounds) {
                place = .kept(sound)
            } else if let link = OriginalLinks.load(project: id, original: original.id, in: links) {
                place = .linked(link)
            } else {
                place = .missing
            }
            return PackagePart(original: original.id, isRecording: original.kind == "audio", bytes: original.bytes ?? 0, sha256: original.sha256, place: place)
        }
    }

    /// The parts that go: those asked for and here. A piece without notes is its PDF or recording, so with nothing of it asked
    /// for, all of it that is here goes.
    func going(_ choice: PackageChoice) -> [PackagePart] {
        let here = parts.filter { $0.place != .missing }
        let asked = here.filter { $0.isRecording ? choice.recordings : choice.pdf }
        return asked.isEmpty && !hasNotes ? here : asked
    }

    /// Whether anything of the piece would go.
    func goes(_ choice: PackageChoice) -> Bool {
        hasNotes || !going(choice).isEmpty
    }
}

/// What the musician chose to send.
struct PackageChoice: Equatable, Sendable {
    enum Receiver: Equatable, Sendable {
        /// Another musician; with the sender's marks, signed.
        case another(marks: Bool, signature: String)
        /// The musician's own other iPad: the pieces whole.
        case own
        /// The same, only the files of pieces that come online by themselves («Файлы для моего iPad»).
        case ownFiles
    }

    var receiver: Receiver
    var pdf = true
    var recordings = true
}

/// A package made, and the titles of the pieces a file of which could not be read in its folder, so it stayed out.
struct PackageMade: Equatable, Sendable {
    let contents: PackageContents
    let without: [String]
}

/// Pieces of the library written into a package (decision record 0051): one for another musician, or for the musician's own
/// other iPad. Nothing in the library changes. What goes of a piece is music-core's to say (`SharedPiece`).
@MainActor
enum PackageSending {
    /// The package of `items`, in their order, written at `url`; `playlist` names the playlist they are, and `open` is
    /// the piece open on the screen, whose last changes go to its file first. One that failed or was stopped leaves no file.
    static func make(
        _ items: [PackageItem], _ choice: PackageChoice, playlist: String? = nil, open: Int32? = nil, at url: URL, app: String = BuildInfo.bundled.version,
        progress: @escaping @Sendable (PackageProgress) -> Void = { _ in }
    ) async -> Result<PackageMade, PackageFailure> {
        if let open { await PieceFileKeeper.shared.settled(open) }
        let aside = FileManager.default.temporaryDirectory.appendingPathComponent("package-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: aside) }
        var pieces: [[String: Any]] = []
        var without: [String] = []
        for item in items where item.goes(choice) {
            let (paths, missed) = await files(item.going(choice), of: pieces.count, in: aside)
            if !missed.isEmpty { without.append(item.title) }
            let originals = item.going(choice).map(\.original).filter { !missed.contains($0) }
            guard item.hasNotes || !originals.isEmpty else { continue }
            pieces.append(["file": item.file.path, "originals": originals, "paths": paths])
        }
        guard !pieces.isEmpty else { return .failure(.files(message: nil)) }
        var fields = receiver(choice.receiver)
        fields["to"] = url.path
        fields["app"] = app
        fields["pieces"] = pieces
        if let playlist { fields["playlist"] = playlist }
        let made = await PackageCore.call(.make, fields, as: PackageContents.self, progress: progress)
        if case .failure = made { try? FileManager.default.removeItem(at: url) }
        return made.map { PackageMade(contents: $0, without: without) }
    }

    private static func receiver(_ receiver: PackageChoice.Receiver) -> [String: Any] {
        switch receiver {
        case .another(let marks, let signature):
            let signed = signature.trimmingCharacters(in: .whitespacesAndNewlines)
            return marks && !signed.isEmpty ? ["for": "another", "marks": true, "signature": signed] : ["for": "another", "marks": marks]
        case .own: return ["for": "self"]
        case .ownFiles: return ["for": "self", "onlyFiles": true]
        }
    }

    /// Where the files outside the project file are, by their originals, one in the musician's folder copied `aside` first; and
    /// the originals whose file could not be read.
    private static func files(_ parts: [PackagePart], of piece: Int, in aside: URL) async -> (paths: [String: String], missed: Set<String>) {
        var paths: [String: String] = [:]
        var missed = Set<String>()
        for (index, part) in parts.enumerated() {
            switch part.place {
            case .inFile: continue
            case .kept(let sound): paths[part.original] = sound.path
            case .missing: missed.insert(part.original)
            case .linked(let link):
                let copy = aside.appendingPathComponent("\(piece)-\(index)")
                guard case .success(let data) = await AwayPdf.bytes(link), written(data, to: copy) else {
                    missed.insert(part.original)
                    continue
                }
                paths[part.original] = copy.path
            }
        }
        return (paths, missed)
    }

    private static func written(_ data: Data, to copy: URL) -> Bool {
        do {
            try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: copy)
            return true
        } catch {
            return false
        }
    }
}
