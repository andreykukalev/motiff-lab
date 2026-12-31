import Foundation

/// A stretch of a recording read by the scan server, as this iPad keeps it (brief 4.12): the notes heard and what the musician knew, from
/// which music-core works the bars out again each time (`recording.bars`), and the chords they put right.
struct RecordingRead: Codable, Equatable, Sendable {
    let start: Int
    let end: Int
    /// The fields `recording.bars` and `sources.notes.hear` take, as JSON.
    let heard: Data
    /// The key the musician named; nil for none.
    var key: RecordingFrameAnswer.Key?
    /// The notes made of it in the piece, their id; nil until «Открыть как ноты».
    var notes: String?
    /// The musician's own chord of a bar, by the bar's start; an empty one says there is none.
    var chords: [Int: String] = [:]

    var stretch: Range<Int> { start..<max(end, start) }

    /// `heard` and `entered`: what the server heard and what the musician named, as the facade takes them.
    init(_ stretch: Range<Int>, heard: [String: Any], entered: [String: Any], key: RecordingFrameAnswer.Key?) {
        (start, end) = (stretch.lowerBound, stretch.upperBound)
        self.key = key
        var fields = heard
        fields["tempo"] = "live"
        fields["sentFromMs"] = stretch.lowerBound
        if !entered.isEmpty { fields["entered"] = entered }
        self.heard = (try? JSONSerialization.data(withJSONObject: fields)) ?? Data()
    }

    /// The musician's `own` chords of the reading before, each on the bar of this one that starts nearest to its own; the others, which are
    /// answered, are kept too, for a reading that has their bar again.
    mutating func carry(_ own: [Int: String], onto bars: [RecordingBarsAnswer.Bar]) -> [(key: Int, value: String)] {
        chords = [:]
        var homeless: [(key: Int, value: String)] = []
        for chord in own.sorted(by: { $0.key < $1.key }) {
            let bar = bars.min { abs($0.startMs - chord.key) < abs($1.startMs - chord.key) }
            if let bar, 2 * abs(bar.startMs - chord.key) < bar.stretch.count, chords[bar.startMs] == nil { chords[bar.startMs] = chord.value } else { homeless.append(chord) }
        }
        for chord in homeless where chords[chord.key] == nil { chords[chord.key] = chord.value }
        return homeless
    }

    /// The fields of `heard`.
    var fields: [String: Any] { (try? JSONSerialization.jsonObject(with: heard)) as? [String: Any] ?? [:] }

    /// `recording.bars`' request.
    func request(language: String) -> String {
        var fields = fields
        fields["language"] = language
        fields["naming"] = NoteNaming.kept().rawValue
        if let key { fields["key"] = key.fields }
        return facadeRequest(fields)
    }
}

/// The stretches read of each recording, on this iPad only: never in the piece's file, for a build before would not keep them, and never
/// online. A file a recording in Application Support, `RecordingReads/<environment>/<piece>/<recording>.json`.
struct RecordingReads: Sendable {
    let root: URL

    static var standard: RecordingReads { RecordingReads(root: OriginalSounds.kept("RecordingReads")) }

    private func file(_ project: String, _ original: String) -> URL {
        OriginalSounds.folder(project: project, in: root).appendingPathComponent(OriginalSounds.safe(original)).appendingPathExtension("json")
    }

    /// Those of the recording, in its order; none where there are none or they cannot be read.
    func reads(of original: String, in project: String) -> [RecordingRead] {
        guard let data = try? Data(contentsOf: file(project, original)) else { return [] }
        return ((try? JSONDecoder().decode([RecordingRead].self, from: data)) ?? []).sorted { $0.start < $1.start }
    }

    /// Keeps `read` in place of the one of the same stretch.
    func keep(_ read: RecordingRead, of original: String, in project: String) throws {
        let reads = reads(of: original, in: project).filter { $0.stretch != read.stretch } + [read]
        try FileManager.default.createDirectory(at: OriginalSounds.folder(project: project, in: root), withIntermediateDirectories: true)
        try JSONEncoder().encode(reads).write(to: file(project, original), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// The piece is deleted from this iPad.
    func removeAll(of project: String) {
        try? FileManager.default.removeItem(at: OriginalSounds.folder(project: project, in: root))
    }
}
